{-# LANGUAGE RecordWildCards #-}
{-# LANGUAGE TypeApplications #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE AllowAmbiguousTypes #-}

module Dialect.Tensor (
    module Dialect.Tensor,
    module Constraint
) where

import Ast
import MLIRGen

import Dialect.Arith

import Dialect.General

import Semantics.Capabilities

import Test.QuickCheck hiding (arbitrary, elements, Result)
import Constraint
import Dialect.Func
import Utils
import Control.Monad
import Dialect.Builtin

import Semantics.ScopedTable
import Semantics.Embedding.InterpEffects.Scope
import Semantics.Capabilities.ConcreteTypeEnvSem ( HasConcreteTypeEnvSem )
import Semantics.Embedding.Base
import Semantics.Interpreter.Arith
import Data.Sum
import Control.Lens hiding (elements)
import AstPrinting
import Semantics.Interpreter.Loops

getConcreteShapeOfTensor :: Type -> Maybe [Int]
getConcreteShapeOfTensor (MkTensorType (C tShape) _) = extractConcreteShape tShape
getConcreteShapeOfTensor _ = Nothing

getTensorTypes :: (HasTypeEnv s) => (Type -> Bool) -> MLIRGen s [Type]
getTensorTypes cond = do
    ttypes <- valuesWhere @ValueId isTensorType
    return $ filter cond ttypes

tensorOfRank :: Int -> Type -> Bool
tensorOfRank n = \case
    ConcreteShape s _ -> length s == n
    _ -> False

genTensorI64Constants :: (HasVarId s, HasTypeEnv s) => [Int] -> MLIRGen s [MOperation]
genTensorI64Constants dims = do
    let d1s = permutationsOfLength 1 dims
        d2s = permutationsOfLength 2 dims
        d3s = permutationsOfLength 3 dims
        d4s = permutationsOfLength 4 dims
        d5s = permutationsOfLength 5 dims
    os <- mapM genTensorI64Constant (d1s ++ d2s ++ d3s ++ d4s ++ d5s)
    as <- replicateM 3 (genArithConstantI 64)
    return $ os ++ as

tensorOf :: (Arbitrary a) => ([Int] -> MLIRGen s a) -> [Int] -> MLIRGen s [a]
tensorOf f ls = vectorOfM (f (tail ls)) (head ls)
tensor1d :: (Arbitrary a) => [Int] -> MLIRGen s [a]
tensor1d [l] = vectorOfM arbitrary l
tensor1d ls = genError $ "input list to `tensor1d'` must be a singleton, but has actual length " ++ show (length ls)
tensor2d :: (Arbitrary a) => [Int] -> MLIRGen s [[a]]
tensor2d = tensorOf tensor1d
tensor3d :: (Arbitrary a) => [Int] -> MLIRGen s [[[a]]]
tensor3d = tensorOf tensor2d
tensor4d :: (Arbitrary a) => [Int] -> MLIRGen s [[[[a]]]]
tensor4d = tensorOf tensor3d
tensor5d :: (Arbitrary a) => [Int] -> MLIRGen s [[[[[a]]]]]
tensor5d = tensorOf tensor4d

-- generate constants
genTensorConstant' :: (HasVarId s, HasTypeEnv s) => MLIRGen s DenseConstant -> Type -> MLIRGen' s [Value]
genTensorConstant' genDense tensorTy = do
    dc <- liftMLIRGen genDense
    operation' "arith.constant" [] ["value" :^ DenseAttr tensorTy dc] ([]-->[tensorTy]) []

genTensorNDConstant' :: (HasVarId s, HasTypeEnv s)
    => ([Int] -> MLIRGen s b) -> [Int] -> (b -> DenseConstant) -> Type -> MLIRGen' s [Value]
genTensorNDConstant' ndGen dims tensorTy eTy = genTensorConstant' (tensorTy <$> ndGen dims) (MkTensorType (C (map I dims)) eTy)

genTensor1DConstant' :: (Arbitrary a, HasVarId s, HasTypeEnv s)
    => [Int] -> ([a] -> DenseConstant) -> Type -> MLIRGen' s [Value]
genTensor1DConstant' = genTensorNDConstant' tensor1d

genTensor2DConstant' :: (Arbitrary a, HasVarId s, HasTypeEnv s)
    => [Int] -> ([[a]] -> DenseConstant) -> Type -> MLIRGen' s [Value]
genTensor2DConstant' = genTensorNDConstant' tensor2d

genTensor3DConstant' :: (Arbitrary a, HasVarId s, HasTypeEnv s)
    => [Int] -> ([[[a]]] -> DenseConstant) -> Type -> MLIRGen' s [Value]
genTensor3DConstant' = genTensorNDConstant' tensor3d

genTensor4DConstant' :: (Arbitrary a, HasVarId s, HasTypeEnv s)
    => [Int] -> ([[[[a]]]] -> DenseConstant) -> Type -> MLIRGen' s [Value]
genTensor4DConstant' = genTensorNDConstant' tensor4d

genTensor5DConstant' :: (Arbitrary a, HasVarId s, HasTypeEnv s)
    => [Int] -> ([[[[[a]]]]] -> DenseConstant) -> Type -> MLIRGen' s [Value]
genTensor5DConstant' = genTensorNDConstant' tensor5d

genTensor1dI64Constant' :: (HasVarId s, HasTypeEnv s) => [Int] -> MLIRGen' s [Value]
genTensor1dI64Constant' ns = genTensor1DConstant' ns Int1D I64

genTensor2dI64Constant' :: (HasVarId s, HasTypeEnv s) => [Int] -> MLIRGen' s [Value]
genTensor2dI64Constant' ts = genTensor2DConstant' ts Int2D I64

genTensor3dI64Constant' :: (HasVarId s, HasTypeEnv s) => [Int] -> MLIRGen' s [Value]
genTensor3dI64Constant' ts = genTensor3DConstant' ts Int3D I64

genTensor4dI64Constant' :: (HasVarId s, HasTypeEnv s) => [Int] -> MLIRGen' s [Value]
genTensor4dI64Constant' ts = genTensor4DConstant' ts Int4D I64

genTensor5dI64Constant' :: (HasVarId s, HasTypeEnv s) => [Int] -> MLIRGen' s [Value]
genTensor5dI64Constant' ts = genTensor5DConstant' ts Int5D I64

genTensorI64Constant' :: (HasVarId s, HasTypeEnv s) => [Int] -> MLIRGen' s [Value]
genTensorI64Constant' ns = case length ns of
    1 -> genTensor1dI64Constant' ns
    2 -> genTensor2dI64Constant' ns
    3 -> genTensor3dI64Constant' ns
    4 -> genTensor4dI64Constant' ns
    5 -> genTensor5dI64Constant' ns
    _ -> liftMLIRGen . genError $
        "genTensorI64Constant: input list must have length 1, 2, 3, 4 or 5, but has length "
        ++ show (length ns)

genTensorI64Constant :: (HasVarId s, HasTypeEnv s) => [Int] -> MLIRGen s MOperation
genTensorI64Constant = getOps . genTensorI64Constant'

genTensorI64ConstantDyn :: (HasVarId s, HasTypeEnv s) => [Int] -> MLIRGen s MOperation
genTensorI64ConstantDyn = getOps . genTensorI64Constant'

emptyOp :: (HasVarId s, HasTypeEnv s) => Type -> MLIRGen' s [Value]
emptyOp tty = operation' "tensor.empty" [] [] ([]-->[tty]) []

getTensorPrintFn :: (HasVarId s, HasTypeEnv s, Scoping s) => Type -> MLIRGen s MOperation
getTensorPrintFn ty =
    let exception = error "getTensorPrintFn: tensor print functions can only be generated for integer/float tensors"
    in case ty of
        MkTensorType {..} ->
            let eTySuffix
                    | floatLike _tensorElemTy = "F"
                    | fixedWidthIntLike _tensorElemTy = "I"
                    | otherwise = exception
            in makeFuncFuncStubOp (MkFuncType [ty] []) $ "printMemref" ++ eTySuffix ++ show (widthOfType _tensorElemTy)
        _ -> exception

-- ======================= Generators =======================
-- need to keep track of _concrete_ types too in case of casting to dynamic types
-- need to track of _concrete_ values too to ensure operations don't go out of bounds

-- tensor.generate (create based on yield)  -- DONE concrete shape, existence of concrete values / generation of values

-- tensor.pad                       -- need to generate a region

-- tensor.extract (tensor read op)  -- DONE concretes shape, existence of concrete value / generation of values
-- tensor.extract_slice             -- concretes shape, existence of concrete value / generation of values
-- tensor.insert                    -- concretes shape, existence of concrete value / generation of values
-- tensor.insert_slice              -- concretes shape, existence of concrete value / generation of values
-- tensor.dim                       -- concretes shape, existence of concrete value / generation of values

-- tensor.cast                      -- DONE concrete shape
-- tensor.collapse_shape (flattens ranks?)  -- concrete shape
-- tensor.expand_rank (expands ranks?)      -- concrete shape
-- tensor.concat                    -- concrete shape

-- tensor.from_elements             -- similar to arith constant, nothing
-- tensor.rank                      -- nothing 
-- tensor.yield                     -- DONE nothing 

-- tensor.gather                    -- IGNORING FOR NOW

genGenerate :: forall tInt tIntTensor ts t s . (
    t ~ MLIRTypes ts, Eq t,
    HasVarId s, HasTypeEnv s, Scoping s,
    MLIRInt tInt, '[tInt] :<: ts,
    HasSem t s, HasConcreteTypeEnvSem tInt tIntTensor ts s)
    => Type -> MLIRGen s [MOperation] -> MLIRGen s MOperation
genGenerate baseTy rgnGen = getOps $ do
    -- decide on the concrete type (1-4 dims, size 1-3)
    nDims <- liftMLIRGen $ chooseIntM (1, 4)
    dims :: [Int] <- replicateM nDims (liftMLIRGen $ chooseIntM (1, 3))
    -- choose random values of the index to elide
    elidedIdxs <- liftMLIRGen $ sublistOfM [0..(nDims-1)]
    -- find or generate values equalling the elided indices
    dynIdxValues <- forM elidedIdxs $ \i -> intValEq @tInt @ts Index (toInteger $ dims !! i)
    -- generate the type of the tensor
    let tensorDynShape = C [if i `elem` elidedIdxs then U else I d | (i, d) <- zip [0..] dims]
        tensorTy = MkTensorType tensorDynShape baseTy
        elidedIdxTypes = replicate (length elidedIdxs) Index
    -- generate the region
    operation' "tensor.generate" dynIdxValues [] (elidedIdxTypes-->[tensorTy]) [
        region Standard [do
            -- input are the indices for the concrete types
            blkArgs <- values $ replicate nDims Index
            -- generate until the type env contains values of the target type
            mROps <- keepGoingUntil 10 (containsType baseTy) rgnGen
            case mROps of
                Just rOps -> block "bbg0" blkArgs (snoc rOps <$> genTerminator [baseTy] "tensor.yield")
                Nothing -> fail $ "genGenerate: cannot generate a block with target type (" ++ showMlir 0 baseTy ++ ")"
            ]]
    where
        keepGoingUntil :: Int -> MLIRGen s Bool -> MLIRGen s [MOperation] -> MLIRGen s (Maybe [MOperation])
        keepGoingUntil retries' stoppingCond' rgnGen'
            | retries' <= 0 = return Nothing
            | otherwise = do
                batchOps <- rgnGen'
                stop <- stoppingCond'
                if stop then return (Just batchOps) else do
                    restBatchOps <- keepGoingUntil (retries'-1) stoppingCond' rgnGen
                    return $ (batchOps ++) <$> restBatchOps
        containsType :: Type -> MLIRGen s Bool
        containsType targetType = do
            tenv <- getVisible @ValueId @Type
            return $ targetType `elem` elements tenv

genIndexFor :: ArrayShape -> MLIRGen s ArrayIndex
genIndexFor = foldr
      (\s -> (<*>) ((:) <$> chooseIntM (0, s-1)))
      (return [])

mkExtract :: forall tInt t ts s . (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt,
    '[tInt] :<: ts,
    Eq t, HasVarId s, HasSem t s, HasTypeEnv s) 
    => ValueId -> ArrayIndex -> MLIRGen s MOperation
mkExtract tsorVal ixs = getOps $ do
    readIdxValues <- intValsEq @tInt @ts Index (map toInteger ixs)
    tensorTy <- liftMLIRGen $ valueOfUnsafe @ValueId @Type tsorVal
    -- create extract operation
    let indexTys = replicate (length ixs) Index
    operation' "tensor.extract" (MkVal tensorTy tsorVal : readIdxValues) [] ((tensorTy : indexTys)-->[_tensorElemTy tensorTy]) []

genExtract :: forall tInt tIntTensor t ts s . (
    t ~ MLIRTypes ts,
    MLIRInt tInt,
    '[tInt] :<: ts,
    Eq t, HasVarId s, HasSem t s, HasTypeEnv s, HasConcreteTypeEnvSem tInt tIntTensor ts s, HasUsageStatus s) => MLIRGen s MOperation
genExtract = do
    -- pick a _tensor_ at random, where its values are not undefined
    vid <- chooseWellDefined isTensorType
    -- get the tensor's concrete type
    concTy <- valueOfUnsafe @ValueId @ConcreteType vid
    let ixs = concreteShape concTy
    -- generate values that are in range for the tensor (or pick existing index values)
    readIdx <- genIndexFor ixs
    -- create values for the ixs
    mkExtract @tInt @t vid readIdx

-- just _use_ the semantics, don't worry about _evaluating_ the semantics!
genCast :: forall tX tXTensor ts s . (HasVarId s, HasTypeEnv s, HasConcreteTypeEnvSem tX tXTensor ts s) => MLIRGen s MOperation
genCast = do
    Just vid <- chooseKeyWithValueWhere @ValueId @ConcreteType isCompoundType
    CT ixs bty <- valueOfUnsafe vid
    fromTy :: Type <- valueOfUnsafe vid
    -- pick a new type for the variable at random
    ns <- elementsM (castableShapes ixs)
    -- add the cast operation
    let newTy = MkTensorType ns bty
    Single <$> operation "tensor.cast" [MkVal fromTy vid] [] ([fromTy]-->[newTy]) []
    where
        -- just elide _one_ of the indices
        elideIndex :: Int -> [Int] -> TensorShape
        elideIndex i ixs = C $ map I (take i ixs) ++ [U] ++ map I (drop (i+1) ixs)
        castableShapes :: [Int] -> [TensorShape]
        castableShapes ixs = [elideIndex i ixs | i <- [0..(length ixs - 1)]]