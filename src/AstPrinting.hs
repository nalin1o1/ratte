{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE RecordWildCards #-}
{-# LANGUAGE LambdaCase #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# HLINT ignore "Use ==" #-}
{-# HLINT ignore "Use head" #-}
{-# LANGUAGE FlexibleInstances #-}

module AstPrinting where

import Ast
import Utils

import Data.List hiding (null, insert)
import Control.Lens hiding (to, from, at, op)
import Prelude hiding (showList)
import qualified Data.Set as Set
import Data.Sum

-- IR PRINTING
class ShowMLIR a where
    showMlir :: Int -> a -> String

showMlir' :: ShowMLIR a => a -> String
showMlir' = showMlir 0

showList :: (ShowMLIR a) => [a] -> String
showList as = intercalate ", " (map (showMlir 0) as)

showMlirTuple :: (ShowMLIR a) => [a] -> String
showMlirTuple as = "(" ++ showList as ++ ")"

showResult :: [Result] -> String
showResult [] = ""
showResult as = showList as ++ " = "

instance (ShowMLIR (Sum ts ()), ShowMLIR (t ())) => ShowMLIR (Sum (t ': ts) ()) where
    showMlir :: Int -> Sum (t ': ts) () -> String
    showMlir n mv0 = case decompose mv0 of 
        Right (i :: t ()) -> showMlir n i
        Left mv1 -> showMlir n mv1

instance ShowMLIR (Sum '[] ()) where
    showMlir :: Int -> Sum '[] () -> String
    showMlir _ _ = error "Empty sum type"

instance ShowMLIR String where
    showMlir _ = id

instance ShowMLIR s => ShowMLIR (Maybe s) where
    showMlir _ Nothing = "Nil"
    showMlir n (Just s) = "<<" ++ showMlir n s ++ ">>"

instance ShowMLIR s => ShowMLIR (Set.Set s) where
    showMlir _ s = showMlirTuple (Set.toList s)

instance ShowMLIR Integer where
    showMlir _ = show

instance ShowMLIR Double where
    showMlir _ = show

instance ShowMLIR Dimension where
    showMlir _ (I x) = show x
    showMlir _ U = "?"

instance ShowMLIR TensorShape where
    showMlir _ (C ds) = concatMap (\d -> showMlir 0 d ++ "x") ds
    showMlir _ D = "*x"

instance ShowMLIR Type where
    showMlir _ MkT {..} = typeStr
    showMlir _ MkFuncType {..} = showMlirTuple fromT ++ " -> " ++ showMlirTuple toT
    showMlir n MkTensorType {..} = "tensor<" ++ showMlir n _tensorShape ++ showMlir n _tensorElemTy ++ ">"
    -- showMlir _ x = "!!" ++ show x ++ "!!" 

instance ShowMLIR DenseConstant where
    showMlir :: Int -> DenseConstant -> String
    showMlir _ = let densePrint v = "dense<" ++ show v ++ ">" in \case
        Int1D v -> densePrint v
        Int2D v -> densePrint v
        Int3D v -> densePrint v
        Int4D v -> densePrint v
        Int5D v -> densePrint v
        Float1D v -> densePrint v
        Float2D v -> densePrint v
        Float3D v -> densePrint v
        Float4D v -> densePrint v
        Float5D v -> densePrint v

instance ShowMLIR ValueId where
    showMlir _ v = "%" ++ show (idx v)

instance ShowMLIR Value where
    showMlir n v = showMlir n (valName v)

instance ShowMLIR OperationT where
    showMlir _ (MkOpT it ot) = showMlirTuple it ++ " -> " ++ showMlirTuple ot

instance ShowMLIR Attribute where
    showMlir n at = attrName at ++ "=" ++ showMlir n (attrVal at)

instance ShowMLIR AffineVar where
    showMlir _ av = "d" ++ show (affineVarName av)

instance ShowMLIR AffineMap where
    showMlir _ am = "affine_map<" 
        ++ showMlirTuple (affineInput am) 
        ++ " -> " 
        ++ showMlirTuple (affineOutput am) 
        ++ ">"

instance ShowMLIR AttrValue where
    showMlir _ av = case av of
        IntegerAttr it iv -> show iv ++ " : " ++ showMlir 0 it
        StringAttr sv -> show sv
        FloatAttr it fv -> show fv ++ " : " ++ showMlir 0 it
        TypeAttr tv -> showMlir 0 tv
        ArrayAttr avs -> "[" ++ showList (map (showMlir 0) avs) ++ "]"
        FlatSymbolRefAttr srv -> '@' : srv
        DenseAttr ty dc -> showMlir 0 dc ++ " : " ++ showMlir 0 ty
        DenseIntArrayAttr w _ d -> "array<i" ++ show w ++ ": " ++ showList d ++ ">"
        DenseFloatArrayAttr w _ d -> "array<f" ++ show w ++ ": " ++ showList d ++ ">"
        AffineMapAttr am -> showMlir 0 am

instance ShowMLIR Operation where
    showMlir n op 
        | isCustomLinAlgOp op = showTab n ++ printCustomLinAlg n op 
        | otherwise =
            showTab n ++
            showResult (op ^. results) ++
            show (op ^. name) ++
            showMlirTuple (op ^. operands) ++ " " ++
            rgnsStr ++
            attrsStr ++
            ": " ++ showMlir 0 (op ^. opT)
            where
                rgnsStr = if null $ op ^. regions
                    then ""
                    else "(" ++ intercalate ("\n" ++ showTab (n+1) ++ ",") (map (showMlir (n+1)) (op ^. regions)) ++ ") "
                attrsStr = if null $ op ^. attrs
                    then ""
                    else "{" ++ showList (op ^. attrs) ++ "} "

instance ShowMLIR Region where
    showMlir n r = "{\n" ++ intercalate "\n" (map (showMlir n) (blocks r)) ++ "\n" ++ showTab n ++ "}"

instance ShowMLIR TypedValueId where
    showMlir :: Int -> TypedValueId -> String
    showMlir _ tv = showMlir 0 (valName $ getVal tv) ++ " : " ++ showMlir 0 (valType $ getVal tv)

instance ShowMLIR Block where
    showMlir n b = showTab n ++ "^" ++ blockName b ++ showMlirTuple (blockArgs b) ++ ": \n" ++
        intercalate "\n" (map (showMlir (n+1)) (ops b))

-- For debug only. The code is not compilable by MLIR and is intentional.
-- We never want to print out MOperations directly. It is an intermediate type within the fuzzer
printMOp :: Int -> MOperation -> String
printMOp n mop = case mop of
    Single op' -> "Single: \n" ++ showMlir n op'
    Seq mops -> "Seq: \n" ++ intercalate ";;\n" (map (printMOp n) mops)

-- ==================== LinAlg (DestinationStyle) op printing ====================
isCustomLinAlgOp :: Operation -> Bool
isCustomLinAlgOp op = isDestinationStyleOp op || isBroadcastOp op || isGenericOp op

printCustomLinAlg :: Int -> Operation -> String
printCustomLinAlg n op 
    | isGenericOp op = printGenericOp n op
    | isDestinationStyleOp op = printDestinationStyleOp n op
    | isBroadcastOp op = printBroadcastOp n op
    | otherwise = error $ "printCustomLinAlg: " ++ op ^. name ++ " is not a custom linalg op"

-- == for linalg.broadcast (special case for some reason)
dimensionsStr :: Operation -> String
dimensionsStr op = case op `getAttr` "dimensions" of
    Just DenseIntArrayAttr {..} -> " dimensions = [" ++ showList getIntsRawData ++ "]"
    Just _ -> error "dimensionsStr: dimensions attr is not DenseIntArrayAttr"
    Nothing -> ""

isBroadcastOp :: Operation -> Bool
isBroadcastOp op = op ^. name == "linalg.broadcast"

printBroadcastOp :: Int -> Operation -> String
printBroadcastOp _ op = 
    showResult (op ^. results) ++ 
        op ^. name ++ 
        printLinAlgSegments op ++
        dimensionsStr op

isGenericOp :: Operation -> Bool
isGenericOp op = op ^. name == "linalg.generic"

printGenericOp :: Int -> Operation -> String
printGenericOp n op = 
    let indexingMaps = op `getAttrUnsafe` "indexing_maps"
        iteratorTypes = op `getAttrUnsafe` "iterator_types"
    in showResult (op ^. results) ++ 
        op ^. name ++ " {\n" ++ 
        showTab (n+1) ++ "indexing_maps=" ++ showMlir n indexingMaps ++ ",\n" ++ 
        showTab (n+1) ++ "iterator_types=" ++ showMlir n iteratorTypes ++ "\n" ++ 
        showTab n ++ "}" ++
        printLinAlgSegments op ++ " " ++
        showMlir n (head $ op ^. regions) ++
       " -> " ++ showMlirTuple (to $ op ^. opT)

-- == for the rest of linalg special printing ops
isSegmentSizes :: AttrValue -> Bool
isSegmentSizes DenseIntArrayAttr {..} = getIntArrSize == 2
isSegmentSizes _ = False

isDestinationStyleOp :: Operation -> Bool
isDestinationStyleOp op = 
       op `hasAttr` "operandSegmentSizes" .&. isSegmentSizes 
    && op ^. name `elem` [
        "linalg.fill"
      , "linalg.matmul"
      , "linalg.batch_matmul"
      , "linalg.matvec"
      , "linalg.batch_matvec"
      , "linalg.pooling_nchw_max"
      , "linalg.conv_1d"
      , "linalg.conv_1d_ncw_fcw"
      , "linalg.conv_2d_ngchw_gfchw"
      , "linalg.conv_3d_ndhwc_dhwcf"
      , "linalg.log"
      , "linalg.negf"
      , "linalg.max"
      , "linalg.mul"
      , "linalg.sub"
      ]

printDestinationStyleOp :: Int -> Operation -> String
printDestinationStyleOp _ op =
    showResult (op ^. results) ++ 
       op ^. name ++ 
       printLinAlgSegments op ++
       " -> " ++ showMlirTuple (to $ op ^. opT)

getSegmentSizes :: Operation -> [Integer]
getSegmentSizes op 
    | op `hasAttr` "operandSegmentSizes" .&. isSegmentSizes 
        = getIntsRawData $ op `getAttrUnsafe` "operandSegmentSizes"
    | otherwise = error $ op ^. name ++ ": operandSegmentSizes not present."

printLinAlgSegment :: Integral a => Operation -> a -> a -> String
printLinAlgSegment op begin end = 
    let slice :: Integral i => i -> i -> [a] -> [a]
        slice begin' end' ls = drop (fromIntegral begin') $ take (fromIntegral end') ls
        segmentVals = slice begin end (op ^. operands)
        segmentTys = slice begin end (from $ op ^. opT)
    in showList segmentVals ++ " : " ++ showList segmentTys

printLinAlgSegments :: Operation -> String
printLinAlgSegments op = 
    let segmentIdxs = scanl (+) 0 (getSegmentSizes op)
        segments = zip (init segmentIdxs) (tail segmentIdxs) 
    in " ins(" ++ uncurry (printLinAlgSegment op) (segments !! 0)  ++ ")" ++ 
       " outs(" ++ uncurry (printLinAlgSegment op) (segments !! 1) ++ ")"