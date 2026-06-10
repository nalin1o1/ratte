{-# LANGUAGE BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances, FlexibleContexts, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Interpreter.Types.TensorImpl where

import Ast
import Utils

import AstPrinting

import Semantics.Interpreter.Loops
import Semantics.Interpreter.Arith
import Semantics.Interpreter.Tensor
import Semantics.Interpreter.Types.IntImpl
import Semantics.Interpreter.Types.FloatImpl
import Semantics.Interpreter.Vector

import Prelude as P
import Data.List as L
import Data.Vector as V hiding ((++))
import Data.Functor.Classes
import Semantics.Embedding.Base
import Data.Maybe
import Control.Applicative

data DynTensor e where
    DTensor :: ArrayShape -> Vector (Maybe e) -> DynTensor e
    -- attempt was made to define DynTensor as...
    -- DTensor :: Array B ix e -> DynTensor e
    -- but this failed because I couldn't get the indexing to work, which is a 
    -- function of type `:: ix' -> DTensor e -> e`
    -- but we need to have type-level equality of `ix` and `ix'` for this to be
    -- defineable, since indexing requires calling 
    -- `(!) :: Array B ix e -> ix -> e`

instance Eq e => Eq (DynTensor e) where
    (==) (DTensor s1 v1) (DTensor s2 v2) = s1 == s2 && v1 == v2

getTensorShape :: DynTensor e -> ArrayShape
getTensorShape (DTensor shape _) = shape

getTensorVector :: DynTensor e -> Vector (Maybe e)
getTensorVector (DTensor _ vec) = vec

concatTensor :: [DynTensor e] -> DynTensor e
concatTensor ts =
    if allEqual shapes
        then DTensor newShape newVec
        else error "concatTensor: mismatched shapes"
    where
        newVec = V.concat $ P.map getTensorVector ts
        shapes = P.map getTensorShape ts
        newShape = P.length ts : P.head shapes

fromList1d :: (e -> a) -> [Maybe e] -> DynTensor a
fromList1d f vs = DTensor [P.length vs] ((V.map (fmap f) . V.fromList) vs)

fromList2d :: (e -> a) -> [[Maybe e]] -> DynTensor a
fromList2d f vss = concatTensor $ P.map (fromList1d f) vss

fromList3d :: (e -> a) -> [[[Maybe e]]] -> DynTensor a
fromList3d f vsss = concatTensor $ P.map (fromList2d f) vsss

fromList4d :: (e -> a) -> [[[[Maybe e]]]] -> DynTensor a
fromList4d f vssss = concatTensor $ P.map (fromList3d f) vssss

fromList5d :: (e -> a) -> [[[[[Maybe e]]]]] -> DynTensor a
fromList5d f vsssss = concatTensor $ P.map (fromList4d f) vsssss

newtype TensorImpl bt a = TensorImpl (DynTensor (bt a))

instance (Eq (bt a)) => Eq (TensorImpl bt a) where
    (==) (TensorImpl t1) (TensorImpl t2) = t1 == t2

instance (Eq1 bt) => Eq1 (TensorImpl bt) where
    liftEq :: Eq1 bt => (a -> b -> Bool) -> TensorImpl bt a -> TensorImpl bt b -> Bool
    liftEq eq (TensorImpl (DTensor ts1 vec1)) (TensorImpl (DTensor ts2 vec2)) =
        ts1 == ts2 && V.and (V.zipWith ((liftEq . liftEq) eq) vec1 vec2)

instance CompoundStorage bt (TensorImpl bt) where
    readAt_ :: ArrayIndex -> TensorImpl bt a -> Maybe (bt a)
    readAt_ ix (TensorImpl (DTensor shape vec)) = vec V.! defaultFlatIndex shape ix
    writeAt_ :: ArrayIndex -> bt a -> TensorImpl bt a -> TensorImpl bt a
    writeAt_ ix e (TensorImpl (DTensor shape vec)) = TensorImpl $ DTensor shape (vec V.// [(atIx ix, Just e)])
        where atIx = defaultFlatIndex shape
    writeAtMaybe_ :: ArrayIndex -> Maybe (bt a) -> TensorImpl bt a -> TensorImpl bt a
    writeAtMaybe_ ix me (TensorImpl (DTensor shape vec)) = TensorImpl $ DTensor shape (vec V.// [(atIx ix, me)])
        where atIx = defaultFlatIndex shape

    -- Unranked Memref base@ = 0x608000177940 rank = 2 offset = 0 sizes = [1, 3] strides = [3, 1] data = 
    getShape :: TensorImpl bt a -> ArrayShape
    getShape (TensorImpl (DTensor shape _)) = shape
    getOffset :: TensorImpl bt a -> IxType
    getOffset (TensorImpl (DTensor _ _)) = 0 -- default: do not support offsets (since we deal with tensors only)
    getStrides :: TensorImpl bt a -> [IxType]
    getStrides (TensorImpl (DTensor shape _)) = L.tail $ pis_ shape

instance MLIRTensor bt (TensorImpl bt) where
    emptyTensorInit_ :: bt a -> ArrayShape -> TensorImpl bt a
    emptyTensorInit_ e shape = TensorImpl $ DTensor shape (V.replicate (flatVectorSize shape) (Just e))
    emptyTensor_ :: ArrayShape -> TensorImpl bt a
    emptyTensor_ shape = TensorImpl $ DTensor shape (V.replicate (flatVectorSize shape) Nothing)

toIntImpl :: Type -> Integer -> IntImpl ()
toIntImpl ty i = constanti_ (IntegerAttr ty i)

toFloatImpl :: Type -> Double -> FloatImpl ()
toFloatImpl ty f = constantf_ (FloatAttr ty f)

toNullableList1d :: [a] -> [Maybe a]
toNullableList1d = L.map Just

toNullableList2d :: [[a]] -> [[Maybe a]]
toNullableList2d = L.map toNullableList1d

toNullableList3d :: [[[a]]] -> [[[Maybe a]]]
toNullableList3d = L.map toNullableList2d

toNullableList4d :: [[[[a]]]] -> [[[[Maybe a]]]]
toNullableList4d = L.map toNullableList3d

toNullableList5d :: [[[[[a]]]]] -> [[[[[Maybe a]]]]]
toNullableList5d = L.map toNullableList4d

instance MLIRTensorConstant (TensorImpl IntImpl) where
    constantt_ :: AttrValue -> TensorImpl IntImpl ()
    constantt_ (DenseAttr dty dc) = let ety = _tensorElemTy dty in case dc of
        Int1D vs -> TensorImpl $ fromList1d (toIntImpl ety) (toNullableList1d vs)
        Int2D vs -> TensorImpl $ fromList2d (toIntImpl ety) (toNullableList2d vs)
        Int3D vs -> TensorImpl $ fromList3d (toIntImpl ety) (toNullableList3d vs)
        Int4D vs -> TensorImpl $ fromList4d (toIntImpl ety) (toNullableList4d vs)
        Int5D vs -> TensorImpl $ fromList5d (toIntImpl ety) (toNullableList5d vs)
        _ -> error "constantt_ (IntImpl): unsupported dense constant (int only)"
    constantt_ _ = error "constantt_: unsupported attribute"

instance MLIRTensorConstant (TensorImpl FloatImpl) where
    constantt_ :: AttrValue -> TensorImpl FloatImpl ()
    constantt_ (DenseAttr ety dc) = case dc of
        Float1D vs -> TensorImpl $ fromList1d (toFloatImpl ety) (toNullableList1d vs)
        Float2D vs -> TensorImpl $ fromList2d (toFloatImpl ety) (toNullableList2d vs)
        Float3D vs -> TensorImpl $ fromList3d (toFloatImpl ety) (toNullableList3d vs)
        Float4D vs -> TensorImpl $ fromList4d (toFloatImpl ety) (toNullableList4d vs)
        Float5D vs -> TensorImpl $ fromList5d (toFloatImpl ety) (toNullableList5d vs)
        _ -> error "constantt_ (FloatImpl): unsupported dense constant (float only)"
    constantt_ _ = error "constantt_: unsupported attribute"

flatVectorSize :: ArrayShape -> Int
flatVectorSize = P.product

pis_ :: ArrayIndex -> [IxType]
pis_ dims = P.reverse $ L.scanl (*) 1 (P.reverse dims)

--             shape         offset      strides     index         vector elem
toFlatIndex :: ArrayShape -> [IxType] -> [IxType] -> ArrayIndex -> IxType
toFlatIndex shape offset strides ix =
    offset1D + P.sum (P.zipWith3 tMul strides ix coeffs)
    where tMul a' b' c' = a' * b' * c'
          offset1D = P.sum (P.zipWith (*) offset coeffs)
          coeffs = P.tail $ pis_ shape

defaultFlatIndex :: ArrayShape -> ArrayIndex -> IxType
defaultFlatIndex maxDims ixs =
    if checkInBounds maxDims ixs
        then toFlatIndex maxDims zeroes ones ixs
        else error $ "index " ++ show ixs ++ " out of bounds for shape " ++ show maxDims
    where
        ones = P.replicate (L.length maxDims) 1
        zeroes = P.replicate (L.length maxDims) 0
        checkInBounds :: ArrayShape -> ArrayIndex -> Bool
        checkInBounds maxDims' ixs' =
            (L.length maxDims' == L.length ixs') &&
             L.and (L.zipWith (\i m -> (i >= 0) && (i < m)) ixs' maxDims')

printTensor :: Int -> Int -> ArrayShape -> Vector String -> String
printTensor nr _ [_] vs = "[" ++ intercalate (',' : showSpaces (nr+1)) (V.toList vs) ++ "]"
printTensor nr nsp (i:is) vs = "[" ++ intercalate (", \n" ++ showSpaces nsp) (L.map (printTensor nr (nsp+1) is) (split (L.length vs `div` i) vs)) ++ "]"
    where
        -- split n: split into chunks of size n
        split :: Int -> Vector a -> [Vector a]
        split n v =
            let (v0, v') = V.splitAt n v
            in if V.null v0 then [] else v0 : split n v'
printTensor _ _ [] _ = error "printTensor: tensor shape not supplied."

instance ShowMLIR (bt a) => ShowMLIR (TensorImpl bt a) where
    showMlir :: Int -> TensorImpl bt a -> String
    showMlir _ (TensorImpl (DTensor shape vec)) =
        let flatSize = flatVectorSize shape
            showVec = V.map (showMlir 0) vec
        in "shape" ++ show shape ++ ", repr_vector<" ++ show flatSize ++ ">" ++ ", data: " ++  show showVec

instance Printable (bt a) => Printable (TensorImpl bt a) where
    printVal :: TensorImpl bt a -> String
    printVal (TensorImpl (DTensor shape vec)) =
        let showVec = V.map printVal vec
        -- TODO custom printing: between consecutive entries should show (rank+1) spaces
        in printTensor (L.length shape) 1 shape showVec

liftT2 :: (at a -> bt a -> ct a) -> TensorImpl at a -> TensorImpl bt a -> TensorImpl ct a
liftT2 f (TensorImpl (DTensor s1 v1)) (TensorImpl (DTensor s2 v2)) =
    if s1 == s2
        then TensorImpl $ DTensor s1 (V.zipWith (liftA2 f) v1 v2)
        else error "liftT2: mismatched shapes"

foldT2 :: (Maybe (at a) -> Maybe (bt a) -> c) -> (c -> d -> d) -> d -> TensorImpl at a -> TensorImpl bt a -> d
foldT2 g fld e (TensorImpl (DTensor s1 v1)) (TensorImpl (DTensor s2 v2)) =
    if s1 == s2
        then V.foldr fld e (V.zipWith g v1 v2)
        else error "foldT2: mismatched shapes"

foldT2' :: (c -> d -> d) -> d -> (Maybe (at a) -> Maybe (bt a) -> c) -> TensorImpl at a -> TensorImpl bt a -> d
foldT2' fld e g = foldT2 g fld e

instance PartialOrder (bt a) => PartialOrder (TensorImpl bt a) where
    comparable :: TensorImpl bt a -> TensorImpl bt a -> Bool
    comparable (TensorImpl (DTensor s1 _)) (TensorImpl (DTensor s2 _)) = s1 == s2
    (#<=) :: TensorImpl bt a -> TensorImpl bt a -> Bool
    (#<=) = foldT2 (\x y -> fromMaybe False (liftA2 (#<=) x y)) (&&) True

instance Lattice (bt a) => Lattice (TensorImpl bt a) where
    join :: TensorImpl bt a -> TensorImpl bt a -> TensorImpl bt a
    join = liftT2 join
    meet :: TensorImpl bt a -> TensorImpl bt a -> TensorImpl bt a
    meet = liftT2 meet