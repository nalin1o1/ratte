{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE LiberalTypeSynonyms #-}
{-# LANGUAGE FlexibleContexts #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# HLINT ignore "Use head" #-}

module Dialect.LinAlg where

import Ast
import MLIRGen
import AstPrinting

import Dialect.Tensor

import Dialect.General

import Semantics.Capabilities
import Utils

import Control.Monad
import Control.Lens hiding (Equality, from, to)
import Control.Applicative
import Dialect.Builtin

destinationStyleOp :: (HasVarId s, HasTypeEnv s) => String -> [Value] -> [Value] -> MLIRGen' s [Value]
destinationStyleOp opName inputs outputs =
    operation'
        opName (inputs ++ outputs)
        ["operandSegmentSizes" :^ arrayI 32 [fromIntegral $ length inputs, fromIntegral $ length outputs]]
        (map valType (inputs++outputs) --> map valType outputs) []

fillOp :: (HasVarId s, HasTypeEnv s) => AttrValue -> Value -> MLIRGen' s [Value]
fillOp fillVal tsor = do
    [cstant] <- operation' "arith.constant" [] ["value" :^ fillVal] ([]-->[getIntAttrTy fillVal]) []
    destinationStyleOp "linalg.fill" [cstant] [tsor]

-- if output buffer doesnt exist, then assign an arbitrary one. otherwise, create a random buffer
getBufferFor :: (HasVarId s, HasTypeEnv s) => String -> Type -> MLIRGen' s [Value]
getBufferFor opName t = do
    mBufferVal <- liftMLIRGen $ chooseKeyWithValue t
    case mBufferVal of
        Just bufferValId -> return [MkVal t bufferValId]
        Nothing ->
            let err = liftMLIRGen . genError $
                    opName ++ ": only support generation of buffers for concrete-shaped i64 tensors, got: "
                    ++ showMlir' t in
            if _tensorElemTy t == I64 then
                let concreteTensorShape = getConcreteShapeOfTensor t
                in maybe err genTensorI64Constant' concreteTensorShape
            else err

type PartialOpInput = [Type]
type OpInput = [Type]

-- filter for operation that will work with a given type
compatibleTypes :: (Alternative m, Eq (m Type)) =>
       (OpInput -> m Type)     -- result of the operation (in types)
    -> [PartialOpInput]        -- candidate partial inputs
    -> Type                    -- chosen type
    -> [PartialOpInput]        -- valid partial inputs
compatibleTypes opRes ttypes tt
    | isTensorType tt = [ct | ct <- ttypes, empty /= opRes (tt : ct)]
    | otherwise = error "supplied type for searches must be a tensor type"

liftShape :: Alternative a => ([Dimension] -> a [Dimension]) -> OpInput -> a Type
liftShape sOp [t] = case sOp <$> _tensorShape t of
        C css -> (\cs -> t & tensorShape .~ C cs) <$> css
        D -> pure $ t & tensorShape .~ D -- could also be empty here
    -- case sOp <$> _tensorShape t of
    --     C css -> (\cs -> t & tensorShape .~ C cs) <$> css
    --     D -> pure $ t & tensorShape .~ D -- could also be empty here
liftShape _ _ = empty

-- lift the definition of a binary operation on int-shapes to TensorTypes
liftShape2 :: Alternative a => ([Dimension] -> [Dimension] -> a [Dimension]) -> OpInput -> a Type
liftShape2 sOp [t1, t2] = case sOp <$> _tensorShape t1 <*> _tensorShape t2 of
        C css -> (\cs -> t1 & tensorShape .~ C cs) <$> css
        D -> pure $ t1 & tensorShape .~ D -- could also be empty here
liftShape2 _ _ = empty

getCandidateInputs :: (HasTypeEnv s) => (Alternative m, Eq (m Type)) =>
    [Type -> Bool] -> (OpInput -> m Type) -> MLIRGen s [OpInput]
getCandidateInputs fs opTypeDefn = do
    -- `ts !! i` contains possible types for operand `i`
    tss :: [[Type]] <- mapM getTensorTypes fs
    return $ case tss of
        [ts] -> [[t] | t <- ts, empty /= opTypeDefn [t]]
        [t1s, t2s] -> [[t1, t2] | t1 <- t1s, t2 <- t2s, empty /= opTypeDefn [t1, t2]]
        _ -> error $ "only ops with 1 or 2 inputs supported, provided: " ++ show (length fs)

-- assertion: this will always succeed if sufficient types are enumerated at the beginning of the prorgam.
-- since those provide at least a single instance for the operation to successfully generate
genOpInputTypes :: (HasTypeEnv s) =>  (Alternative m, Eq (m Type)) =>
    [Type -> Bool] -> (OpInput -> m Type) -> String -> MLIRGen s OpInput
genOpInputTypes fs opTypeDefn opName = do
    -- candidate inputs types, one list of types for each argument
    inputs <- getCandidateInputs fs opTypeDefn
    if not $ null inputs
        then elementsM inputs
        else genError $ opName ++ ": not possible to instantiate in current environment."

genDestinationStyleOp :: (HasVarId s, HasTypeEnv s) => String -> [Type -> Bool] -> (OpInput -> [Type]) -> MLIRGen s MOperation
genDestinationStyleOp opName fs opTypeDefn = do
    inputTypes :: OpInput <- genOpInputTypes fs opTypeDefn opName
    inputVals <- mapM valOfType inputTypes
    outputType <- elementsM $ opTypeDefn inputTypes
    getOps $ do
        bufferVal <- getBufferFor opName outputType
        destinationStyleOp opName inputVals bufferVal

matMulShape ::  Alternative m => [Dimension] -> [Dimension] -> m [Dimension]
matMulShape [x0, x1] [y0, y1] = if x1 == y0 then pure [x0, y1] else empty
matMulShape _ _ = empty

genMatMul :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genMatMul = genDestinationStyleOp "linalg.matmul" [isNDTensor 2, isNDTensor 2] (liftShape2 matMulShape)

batchMatMulShape :: Alternative m => [Dimension] -> [Dimension] -> m [Dimension]
batchMatMulShape [x0, x1, x2] [y0, y1, y2] = if x0 == y0 then (x0 :) <$> matMulShape [x1, x2] [y1, y2] else empty
batchMatMulShape _ _ = empty

genBatchMatMul :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genBatchMatMul = genDestinationStyleOp "linalg.batch_matmul" [isNDTensor 3, isNDTensor 3] (liftShape2 batchMatMulShape)

batchMatVecShape :: Alternative m => [Dimension] -> [Dimension] -> m [Dimension]
batchMatVecShape [x0, x1, x2] [y0, y1] = if x0 == y0 then (x0 :) <$> matVecShape [x1, x2] [y1] else empty
batchMatVecShape _ _ = empty

genBatchMatvec :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genBatchMatvec = genDestinationStyleOp "linalg.batch_matvec" [isNDTensor 3, isNDTensor 2] (liftShape2 batchMatVecShape)

genBatchMmt4d  :: MLIRGen s MOperation
genBatchMmt4d  = undefined

broadcastShape :: (Show (m [Int]), Alternative m) => [Dimension] -> m [Dimension]
broadcastShape xs =
    if length xs >= 5
        -- no operations to support tensors with >= 5 dimensions
        then pure xs
        -- expand the operation once, or not at all
        else asum $ [pure (insertAt i (I x) xs) | i <- [0..length xs], x <- [1..8]] ++ [pure xs]

genBroadcast :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genBroadcast = do
    mop <- genDestinationStyleOp "linalg.broadcast" [const True] (liftShape broadcastShape)
    let lastOp = getLastOp mop
        operandAttr = lastOp ^. attrs
        outShape = shapeOfTensorType $ head (to $ lastOp ^. opT)
        inShape = shapeOfTensorType $ head (from $ lastOp ^. opT)
        additionalDims = differingIdx 0 outShape inShape
    return $ mop `setLastOp` (lastOp & attrs .~ operandAttr ++ ["dimensions" :^ arrayI 64 additionalDims])

genFill :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genFill = do
    -- choose a tensor type
    ttypes <- getTensorTypes $ const True
    tt <- elementsM ttypes
    -- get a value of the tensor type and tensor's element type
    tVal <- valOfType tt
    val <- valOfType $ _tensorElemTy tt
    -- fill the tensor
    getOps $ destinationStyleOp "linalg.fill" [val] [tVal]

matVecShape ::  Alternative m => [Dimension] -> [Dimension] -> m [Dimension]
matVecShape [x0, x1] [y0] = if x1 == y0 then pure [x0] else empty
matVecShape _ _ = empty

genMatVec :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genMatVec = genDestinationStyleOp "linalg.matvec" [isNDTensor 2, isNDTensor 1] (liftShape2 matVecShape)

elementWiseOp :: (HasVarId s, HasTypeEnv s) => String -> Int -> (Type -> Bool) -> MLIRGen s MOperation
elementWiseOp opName n f = do
    ttypes <- getTensorTypes f
    tt <- elementsM ttypes
    args <- replicateM (n+1) $ valOfType tt
    getOps $ destinationStyleOp opName (init args) [last args]

genLog :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genLog = elementWiseOp "linalg.log" 1 floatTensorLike

genMax :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genMax = elementWiseOp "linalg.max" 2 anyType

genMul :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genMul = elementWiseOp "linalg.mul" 2 anyType

genNegf :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genNegf = elementWiseOp "linalg.negf" 1 floatTensorLike

genSub :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genSub = elementWiseOp "linalg.sub" 2 anyType

poolingNchwMaxShape :: Alternative m => [Dimension] -> [Dimension] -> m [Dimension]
poolingNchwMaxShape [I n, I ch, I h, I w] [I kh, I kw] = asum [pure [I n, I ch, I h', I w'] | h' <- [1..h-kh+1], w' <- [1..w-kw+1]]
poolingNchwMaxShape _ _ = empty

genPoolingNchwMax :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genPoolingNchwMax = genDestinationStyleOp "linalg.pooling_nchw_max" [isNDTensor 4, isNDTensor 2] (liftShape2 poolingNchwMaxShape)

-- output can be a 1d vector, index anything from [1..x0-y0+1]
conv1dShape ::  Alternative m => [Dimension] -> [Dimension] -> m [Dimension]
conv1dShape [I x0] [I y0] = asum [pure [I i] | i <- [1..(x0-y0+1)]]
conv1dShape _ _ = empty

genConv1d :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genConv1d = genDestinationStyleOp "linalg.conv_1d" [isNDTensor 1, isNDTensor 1] (liftShape2 conv1dShape)

conv1dNcwFcwShape ::  Alternative m => [Dimension] -> [Dimension] -> m [Dimension]
conv1dNcwFcwShape [I n, I ch, I iw] [I f, I ch', I fw] = if ch == ch' then asum [pure [I n, I f, I x] | x <- [1..(iw-fw+1)]] else empty
conv1dNcwFcwShape _ _ = empty

genConv1dNcwFcw :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genConv1dNcwFcw = genDestinationStyleOp "linalg.conv_1d_ncw_fcw" [isNDTensor 3, isNDTensor 3] (liftShape2 conv1dNcwFcwShape)

conv2dNgchwGfchwShape :: Alternative m => [Dimension] -> [Dimension] -> m [Dimension]
conv2dNgchwGfchwShape [I n, I g, I ch, I h, I w] [I g', I f, I ch', I h', I w'] =
    if g == g' && ch == ch' then asum [pure [I n, I g, I f, I hc, I wc] | hc <- [1..(h-h'+1)], wc <- [1..(w-w'+1)]] else empty
conv2dNgchwGfchwShape _ _ = empty

genConv2dNgchwGfchw :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genConv2dNgchwGfchw = genDestinationStyleOp "linalg.conv_2d_ngchw_gfchw" [isNDTensor 5, isNDTensor 5] (liftShape2 conv2dNgchwGfchwShape)

conv3dNdhwcDhwcfShape :: Alternative m => [Dimension] -> [Dimension] -> m [Dimension]
conv3dNdhwcDhwcfShape [I n, I d, I h, I w, I ch] [I d', I h', I w', I ch', I f] =
    if ch == ch' then asum [pure [I n, I dc, I hc, I wc, I f] | hc <- [1..(h-h'+1)], wc <- [1..(w-w'+1)], dc <- [1..(d-d'+1)]] else empty
conv3dNdhwcDhwcfShape _ _ = empty

genConv3dNdhwcDhwcf :: (HasVarId s, HasTypeEnv s) => MLIRGen s MOperation
genConv3dNdhwcDhwcf = genDestinationStyleOp "linalg.conv_3d_ndhwc_dhwcf" [isNDTensor 5, isNDTensor 5] (liftShape2 conv3dNdhwcDhwcfShape)

-- skipping this for now: have too much UB to worry about here
genMap :: MLIRGen s MOperation
genMap = undefined

linAlgGens :: (HasVarId s, HasTypeEnv s) => [MLIRGen s MOperation]
linAlgGens = [
      genFill
    , genMatMul, genBatchMatMul
    , genMatVec, genBatchMatvec
    , genBroadcast
    , genPoolingNchwMax
    , genConv1d, genConv1dNcwFcw
    , genConv2dNgchwGfchw
    , genConv3dNdhwcDhwcf
    , genMul, genSub]
{- unsupported:
-- due to floating points
    linalg.abs (linalg::AbsOp)
    linalg.conv_2d_nhwc_fhwc_q (linalg::Conv2DNhwcFhwcQOp)
    linalg.conv_2d_nhwc_hwcf_q (linalg::Conv2DNhwcHwcfQOp)
    linalg.depthwise_conv_2d_nhwc_hwc_q (linalg::DepthwiseConv2DNhwcHwcQOp)
    linalg.depthwise_conv_2d_nhwc_hwcm_q (linalg::DepthwiseConv2DNhwcHwcmQOp)
    linalg.floor (linalg::FloorOp)
    linalg.quantized_batch_matmul (linalg::QuantizedBatchMatmulOp)
    linalg.quantized_matmul (linalg::QuantizedMatmulOp)
    linalg.conv_3d_ndhwc_dhwcf_q (linalg::Conv3DNdhwcDhwcfQOp)
    linalg.exp (linalg::ExpOp)
    linalg.log (linalg::LogOp)
    linalg.negf (linalg::NegfOp)
    linalg.softmax (linalg::SoftmaxOp)
-- introduces inherent randomness
    linalg.fill_rng_2d (linalg::FillRng2DOp) (is random)
-}

{- unimplemented:
    linalg.add (linalg::AddOp)
    linalg.batch_matmul_transpose_a (linalg::BatchMatmulTransposeAOp)
    linalg.batch_matmul_transpose_b (linalg::BatchMatmulTransposeBOp)
    linalg.batch_mmt4d (linalg::BatchMmt4DOp)
    linalg.batch_reduce_matmul (linalg::BatchReduceMatmulOp)
    linalg.batch_vecmat (linalg::BatchVecmatOp)
    linalg.ceil (linalg::CeilOp)
    linalg.conv_1d_nwc_wcf (linalg::Conv1DNwcWcfOp)
    linalg.conv_2d_nchw_fchw (linalg::Conv2DNchwFchwOp)
    linalg.conv_2d_ngchw_fgchw (linalg::Conv2DNgchwFgchwOp)
    linalg.conv_2d_nhwc_fhwc (linalg::Conv2DNhwcFhwcOp)
    linalg.conv_2d_nhwc_hwcf (linalg::Conv2DNhwcHwcfOp)
    linalg.conv_2d (linalg::Conv2DOp)
    linalg.conv_3d_ncdhw_fcdhw (linalg::Conv3DNcdhwFcdhwOp)
    linalg.conv_3d (linalg::Conv3DOp)
    linalg.copy (linalg::CopyOp)
    linalg.depthwise_conv_1d_ncw_cw (linalg::DepthwiseConv1DNcwCwOp)
    linalg.depthwise_conv_1d_nwc_wc (linalg::DepthwiseConv1DNwcWcOp)
    linalg.depthwise_conv_1d_nwc_wcm (linalg::DepthwiseConv1DNwcWcmOp)
    linalg.depthwise_conv_2d_nchw_chw (linalg::DepthwiseConv2DNchwChwOp)
    linalg.depthwise_conv_2d_nhwc_hwc (linalg::DepthwiseConv2DNhwcHwcOp)
    linalg.depthwise_conv_2d_nhwc_hwcm (linalg::DepthwiseConv2DNhwcHwcmOp)
    linalg.depthwise_conv_3d_ncdhw_cdhw (linalg::DepthwiseConv3DNcdhwCdhwOp)
    linalg.depthwise_conv_3d_ndhwc_dhwc (linalg::DepthwiseConv3DNdhwcDhwcOp)
    linalg.depthwise_conv_3d_ndhwc_dhwcm (linalg::DepthwiseConv3DNdhwcDhwcmOp)
    linalg.div (linalg::DivOp)
    linalg.div_unsigned (linalg::DivUnsignedOp)
    linalg.dot (linalg::DotOp)
    linalg.elemwise_binary (linalg::ElemwiseBinaryOp)
    linalg.elemwise_unary (linalg::ElemwiseUnaryOp)
    linalg.generic (linalg::GenericOp)
    linalg.index (linalg::IndexOp)
    linalg.yield (linalg::YieldOp)
    linalg.map (linalg::MapOp)
    linalg.matmul_transpose_a (linalg::MatmulTransposeAOp)
    linalg.matmul_transpose_b (linalg::MatmulTransposeBOp)
    linalg.matmul_unsigned (linalg::MatmulUnsignedOp)
    linalg.max (linalg::MaxOp)
    linalg.mmt4d (linalg::Mmt4DOp)
    linalg.pooling_nchw_sum (linalg::PoolingNchwSumOp)
    linalg.pooling_ncw_max (linalg::PoolingNcwMaxOp)
    linalg.pooling_ncw_sum (linalg::PoolingNcwSumOp)
    linalg.pooling_ndhwc_max (linalg::PoolingNdhwcMaxOp)
    linalg.pooling_ndhwc_min (linalg::PoolingNdhwcMinOp)
    linalg.pooling_ndhwc_sum (linalg::PoolingNdhwcSumOp)
    linalg.pooling_nhwc_max (linalg::PoolingNhwcMaxOp)
    linalg.pooling_nhwc_max_unsigned (linalg::PoolingNhwcMaxUnsignedOp)
    linalg.pooling_nhwc_min (linalg::PoolingNhwcMinOp)
    linalg.pooling_nhwc_min_unsigned (linalg::PoolingNhwcMinUnsignedOp)
    linalg.pooling_nhwc_sum (linalg::PoolingNhwcSumOp)
    linalg.pooling_nwc_max (linalg::PoolingNwcMaxOp)
    linalg.pooling_nwc_max_unsigned (linalg::PoolingNwcMaxUnsignedOp)
    linalg.pooling_nwc_min (linalg::PoolingNwcMinOp)
    linalg.pooling_nwc_min_unsigned (linalg::PoolingNwcMinUnsignedOp)
    linalg.pooling_nwc_sum (linalg::PoolingNwcSumOp)
    linalg.reduce (linalg::ReduceOp)
    linalg.transpose (linalg::TransposeOp)
    linalg.vecmat (linalg::VecmatOp)
-}