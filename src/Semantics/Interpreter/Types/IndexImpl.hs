{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Interpreter.Types.IndexImpl where

import Ast
import AstPrinting
import Semantics.Interpreter.UB
import Semantics.Interpreter.Arith
import Dialect.Builtin
import Semantics.Interpreter.Vector
import Data.Bits
import Data.Functor.Classes
import Semantics.Embedding.Base
import qualified Data.Kind
import Semantics.Interpreter.Types.IntImpl

indexWidth :: Int
indexWidth = 64

newtype IndexImpl (a :: Data.Kind.Type) = IndexImpl {ixImplVal :: Integer} -- stores _unsigned_ values
    deriving (Show, Eq)

instance MLIRInt IndexImpl where
    constanti_ :: AttrValue -> IndexImpl ()
    constanti_ (IntegerAttr Index val) = IndexImpl (toSigned indexWidth val)
    constanti_ av = error $ "`constanti_` should be an Index attribute, got: " ++ showMlir 0 av
    addi_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    addi_ = (+)
    subi_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    subi_ = (-)
    muli_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    muli_ = (*)
    muluiExtended_ :: IndexImpl () -> IndexImpl () -> (IndexImpl (), IndexImpl ())
    muluiExtended_ i1 i2 =
            let w1 = iTypeWidth i1
                extBits = shiftRightUnsigned w1 (toUInt i1 * toUInt i2) (toInteger w1)
            in case i1 of
                IndexImpl _ -> (i1 * i2, IndexImpl extBits)
    mulsiExtended_ :: IndexImpl () -> IndexImpl () -> (IndexImpl (), IndexImpl ())
    mulsiExtended_ i1 i2 =
            let w1 = iTypeWidth i1
                extBits = shiftRightSigned w1 (toSInt i1 * toSInt i2) (toInteger w1)
            in case i1 of
                IndexImpl _ -> (i1 * i2, IndexImpl extBits)
    divsi_ :: IndexImpl () -> IndexImpl () -> Failable (IndexImpl ())
    divsi_ = liftIntFF2 $ divsiOp divSigned
    floorDivsi_ :: IndexImpl () -> IndexImpl () -> Failable (IndexImpl ())
    floorDivsi_ = liftIntFF2 $ divsiOp floorDivSigned
    ceilDivsi_ :: IndexImpl () -> IndexImpl () -> Failable (IndexImpl ())
    ceilDivsi_ = liftIntFF2 $ divsiOp ceilDivSigned
    remsi_ :: IndexImpl () -> IndexImpl () -> Failable (IndexImpl ())
    remsi_ = liftIntFF2 $ divisionOp remSigned
    divui_ :: IndexImpl () -> IndexImpl () -> Failable (IndexImpl ())
    divui_ = liftIntFF2 $ divuiOp divUnsigned
    ceilDivui_ :: IndexImpl () -> IndexImpl () -> Failable (IndexImpl ())
    ceilDivui_ = liftIntFF2 $ divuiOp ceilDivUnsigned
    remui_ :: IndexImpl () -> IndexImpl () -> Failable (IndexImpl ())
    remui_ = liftIntFF2 $ divisionOp remUnsigned
    extsi_ :: Int -> IndexImpl () -> IndexImpl ()
    extsi_ _ _ = error "arith.extsi: fixed-width integer expected."
    extui_ :: Int -> IndexImpl () -> IndexImpl ()
    extui_ _ _ = error "arith.extui: fixed-width integer expected."
    trunci_ :: Int -> IndexImpl () -> IndexImpl ()
    trunci_ _ _ = error "arith.trunci: fixed-width integer expected."
    andi_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    andi_ = lift2 (\_ i1 i2 -> i1 .&. i2)
    ori_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    ori_ = lift2 (\_ i1 i2 -> i1 .|. i2)
    xori_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    xori_ = lift2 (\_ i1 i2 -> i1 `xor` i2)
    minui_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    minui_ x y = if toUInt x < toUInt y then x else y
    maxui_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    maxui_ x y = if toUInt x > toUInt y then x else y
    minsi_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    minsi_ = min
    maxsi_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    maxsi_ = max

    mkInt :: Int -> Integer -> IndexImpl a
    mkInt _ = IndexImpl
    iEq :: IndexImpl () -> IndexImpl () -> Bool
    iEq (IndexImpl i1) (IndexImpl i2) = i1 == i2
    iTypeWidth :: IndexImpl a -> Int
    iTypeWidth _ = indexWidth
    reprVal :: IndexImpl a -> Integer
    reprVal (IndexImpl v) = v

instance MLIRIntBool IndexImpl IntImpl where
    adduiExtended_ :: IndexImpl () -> IndexImpl () -> (IndexImpl (), IntImpl ())
    adduiExtended_ i1 i2
        | toUInt i1 + toUInt i2 > maxUnsigned (iTypeWidth i1) = (i1 + i2, true @IntImpl)
        | otherwise = (i1 + i2, false @IntImpl)
    shli_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    shli_ = lift2 shiftLeft
    shrsi_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    shrsi_ = lift2 shiftRightSigned
    shrui_ :: IndexImpl () -> IndexImpl () -> IndexImpl ()
    shrui_ = lift2 shiftRightUnsigned
    cmpi_ :: AttrValue -> IndexImpl () -> IndexImpl () -> IntImpl ()
    cmpi_ (IntegerAttr I64 0) a1 a2 = if iEq a1 a2 then true @IntImpl else false @IntImpl
    cmpi_ (IntegerAttr I64 1) a1 a2 = if iEq a1 a2 then false @IntImpl else true @IntImpl
    cmpi_ (IntegerAttr I64 2) a1 a2 = if toSInt a1 < toSInt a2 then true @IntImpl else false @IntImpl
    cmpi_ (IntegerAttr I64 3) a1 a2 = if toSInt a1 <= toSInt a2 then true @IntImpl else false @IntImpl
    cmpi_ (IntegerAttr I64 4) a1 a2 = if toSInt a1 > toSInt a2 then true @IntImpl else false @IntImpl
    cmpi_ (IntegerAttr I64 5) a1 a2 = if toSInt a1 >= toSInt a2 then true @IntImpl else false @IntImpl
    cmpi_ (IntegerAttr I64 6) a1 a2 = if toUInt a1 < toUInt a2 then true @IntImpl else false @IntImpl
    cmpi_ (IntegerAttr I64 7) a1 a2 = if toUInt a1 <= toUInt a2 then true @IntImpl else false @IntImpl
    cmpi_ (IntegerAttr I64 8) a1 a2 = if toUInt a1 > toUInt a2 then true @IntImpl else false @IntImpl
    cmpi_ (IntegerAttr I64 9) a1 a2 = if toUInt a1 >= toUInt a2 then true @IntImpl else false @IntImpl
    cmpi_ _ _ _ = error "arith.cmpi: invalid comparison predicate."
    select_ :: IntImpl () -> a -> a -> a
    select_ cond x y
        | iEq cond (true @IntImpl) = x
        | iEq cond (false @IntImpl) = y
        | otherwise = error $ "arith.select: select condition must be bool-like, got cond=" ++ showMlir 0 cond

instance MLIRIndex IndexImpl

intToIndex :: (Int -> IntImpl () -> IntImpl ()) -> IntImpl () -> IndexImpl ()
intToIndex castFn i = if iTypeWidth i < indexWidth
    then IndexImpl $ toSInt $ castFn indexWidth i
    else IndexImpl $ toSInt $ trunci_ indexWidth i

indexToInt :: IndexImpl () -> Int -> IntImpl ()
indexToInt ix w = if w < indexWidth
    then trunci_ w $ IntImpl indexWidth $ toSigned indexWidth $ reprVal ix
    else extsi_ w $ IntImpl indexWidth $ toSigned indexWidth $ reprVal ix

instance IndexCast IntImpl IndexImpl where
    indexCast_IntToIndex :: IntImpl () -> IndexImpl ()
    indexCast_IntToIndex = intToIndex extsi_

    indexCast_IndexToInt :: IndexImpl () -> Int -> IntImpl ()
    indexCast_IndexToInt = indexToInt

    indexCastui_IntToIndex :: IntImpl () -> IndexImpl ()
    indexCastui_IntToIndex = intToIndex extui_

    indexCastui_IndexToInt :: IndexImpl () -> Int -> IntImpl ()
    indexCastui_IndexToInt = indexToInt

instance Ord (IndexImpl a) where
    compare :: IndexImpl a -> IndexImpl a -> Ordering
    compare i1 i2 = compare (reprVal i1) (reprVal i2)
    
instance Num (IndexImpl a) where
    (+) :: IndexImpl a -> IndexImpl a -> IndexImpl a
    (+) = lift2 $ as2cOp2 $ (+) @Integer
    (*) :: IndexImpl a -> IndexImpl a -> IndexImpl a
    (*) = lift2 $ as2cOp2 $ (*) @Integer
    (-) :: IndexImpl a -> IndexImpl a -> IndexImpl a
    (-) = lift2 $ as2cOp2 $ (-) @Integer
    abs :: IndexImpl a -> IndexImpl a
    abs (IndexImpl v) = IndexImpl $ abs v
    signum :: IndexImpl a -> IndexImpl a
    signum (IndexImpl v) = IndexImpl $ signum v
    fromInteger :: Integer -> IndexImpl a
    fromInteger = IndexImpl

instance ShowMLIR (IndexImpl a) where
    showMlir _ (IndexImpl i) = show i ++ " : index"

instance Printable (IndexImpl a) where
    printVal :: IndexImpl a -> String
    printVal (IndexImpl v) = show (toUnsigned indexWidth v)

instance Eq1 IndexImpl where
    liftEq :: (a -> b -> Bool) -> IndexImpl a -> IndexImpl b -> Bool
    liftEq _ (IndexImpl i1) (IndexImpl i2) = i1 == i2

instance PartialOrder (IndexImpl a) where
    comparable :: IndexImpl a -> IndexImpl a -> Bool
    comparable (IndexImpl _) (IndexImpl _) = True
    (#<=) :: IndexImpl a -> IndexImpl a -> Bool
    (#<=) (IndexImpl i1) (IndexImpl i2) = i1 <= i2

instance Lattice (IndexImpl a) where
    join :: IndexImpl a -> IndexImpl a -> IndexImpl a
    join (IndexImpl i1) (IndexImpl i2) = IndexImpl $ max i1 i2
    meet :: IndexImpl a -> IndexImpl a -> IndexImpl a
    meet (IndexImpl i1) (IndexImpl i2) = IndexImpl $ min i1 i2