{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Interpreter.Types.IntImpl where

import Ast
import Constraint
import AstPrinting
import Semantics.Interpreter.UB
import Semantics.Interpreter.Arith
import Dialect.Builtin
import Semantics.Interpreter.Vector
import GHC.Integer
import Data.Bits
import Data.Functor.Classes
import Semantics.Embedding.Base
import Semantics.Embedding.Scf
import qualified Data.Kind

data IntImpl (a :: Data.Kind.Type) = IntImpl {iImplWidth :: Int, iImplVal :: Integer} -- stores signed value
    deriving (Show, Eq)

instance MLIRInt IntImpl where
    constanti_ :: AttrValue -> IntImpl ()
    -- constanti_ (IntegerAttr Index val) = IndexImpl (toSigned indexWidth val)
    -- problem here: we are attempting to make constanti_ using tensors.
    constanti_ (IntegerAttr (MkT ty) val) = let w = widthOfType (MkT ty) in IntImpl w (toSigned w val)
    constanti_ av = error $ "MLIRInt `constanti_` be an integer attribute, got: " ++ showMlir 0 av
    addi_ :: IntImpl () -> IntImpl () -> IntImpl ()
    addi_ = (+)
    subi_ :: IntImpl () -> IntImpl () -> IntImpl ()
    subi_ = (-)
    muli_ :: IntImpl () -> IntImpl () -> IntImpl ()
    muli_ = (*)
    muluiExtended_ :: IntImpl () -> IntImpl () -> (IntImpl (), IntImpl ())
    muluiExtended_ i1 i2 =
            let w1 = iTypeWidth i1
                extBits = shiftRightUnsigned w1 (toUInt i1 * toUInt i2) (toInteger w1)
            in case i1 of
                IntImpl _ _ -> (i1 * i2, IntImpl w1 extBits)
    mulsiExtended_ :: IntImpl () -> IntImpl () -> (IntImpl (), IntImpl ())
    mulsiExtended_ i1 i2 =
            let w1 = iTypeWidth i1
                extBits = shiftRightSigned w1 (toSInt i1 * toSInt i2) (toInteger w1)
            in case i1 of
                IntImpl _ _ -> (i1 * i2, IntImpl w1 extBits)
    divsi_ :: IntImpl () -> IntImpl () -> Failable (IntImpl ())
    divsi_ = liftIntFF2 $ divsiOp divSigned
    floorDivsi_ :: IntImpl () -> IntImpl () -> Failable (IntImpl ())
    floorDivsi_ = liftIntFF2 $ divsiOp floorDivSigned
    ceilDivsi_ :: IntImpl () -> IntImpl () -> Failable (IntImpl ())
    ceilDivsi_ = liftIntFF2 $ divsiOp ceilDivSigned
    remsi_ :: IntImpl () -> IntImpl () -> Failable (IntImpl ())
    remsi_ = liftIntFF2 $ divisionOp remSigned
    divui_ :: IntImpl () -> IntImpl () -> Failable (IntImpl ())
    divui_ = liftIntFF2 $ divuiOp divUnsigned
    ceilDivui_ :: IntImpl () -> IntImpl () -> Failable (IntImpl ())
    ceilDivui_ = liftIntFF2 $ divuiOp ceilDivUnsigned
    remui_ :: IntImpl () -> IntImpl () -> Failable (IntImpl ())
    remui_ = liftIntFF2 $ divisionOp remUnsigned
    extsi_ :: Int -> IntImpl () -> IntImpl ()
    extsi_ nw (IntImpl _ v) = IntImpl nw v
    extui_ :: Int -> IntImpl () -> IntImpl ()
    extui_ nw (IntImpl w v) = IntImpl nw $ toSigned nw $ toUnsigned w v
    trunci_ :: Int -> IntImpl () -> IntImpl ()
    trunci_ nw (IntImpl w v) = IntImpl nw $ toSigned nw $ toUnsigned w v `mod` 2^nw
    andi_ :: IntImpl () -> IntImpl () -> IntImpl ()
    andi_ = lift2 (\_ i1 i2 -> i1 `andInteger` i2)
    ori_ :: IntImpl () -> IntImpl () -> IntImpl ()
    ori_ = lift2 (\_ i1 i2 -> i1 `orInteger` i2)
    xori_ :: IntImpl () -> IntImpl () -> IntImpl ()
    xori_ = lift2 (\_ i1 i2 -> i1 `xorInteger` i2)
    minui_ :: IntImpl () -> IntImpl () -> IntImpl ()
    minui_ x y = if toUInt x < toUInt y then x else y
    maxui_ :: IntImpl () -> IntImpl () -> IntImpl ()
    maxui_ x y = if toUInt x > toUInt y then x else y
    minsi_ :: IntImpl () -> IntImpl () -> IntImpl ()
    minsi_ = min
    maxsi_ :: IntImpl () -> IntImpl () -> IntImpl ()
    maxsi_ = max
    
    mkInt :: Int -> Integer -> IntImpl a
    mkInt = IntImpl
    iEq :: IntImpl () -> IntImpl () -> Bool
    iEq (IntImpl 1 i1) (IntImpl 1 i2) = (i1 == i2) || (-i1 == i2)
    iEq v1 v2 = v1 == v2
    iTypeWidth :: IntImpl a -> Int
    iTypeWidth (IntImpl w _) = w
    reprVal :: IntImpl a -> Integer
    reprVal (IntImpl _ v) = v

instance MLIRIntBool IntImpl IntImpl where
    adduiExtended_ :: IntImpl () -> IntImpl () -> (IntImpl (), IntImpl ())
    adduiExtended_ i1 i2
        | toUInt i1 + toUInt i2 > maxUnsigned (iTypeWidth i1) = (i1 + i2, true @IntImpl)
        | otherwise = (i1 + i2, false @IntImpl)
    shli_ :: IntImpl () -> IntImpl () -> IntImpl ()
    shli_ = lift2 shiftLeft
    shrsi_ :: IntImpl () -> IntImpl () -> IntImpl ()
    shrsi_ = lift2 shiftRightSigned
    shrui_ :: IntImpl () -> IntImpl () -> IntImpl ()
    shrui_ = lift2 shiftRightUnsigned
    cmpi_ :: AttrValue -> IntImpl () -> IntImpl () -> IntImpl ()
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

toUnsigned :: Int -> Integer -> Integer
toUnsigned w i
    | i < 0 = 2^w + i
    | otherwise = i

toSigned :: Int -> Integer -> Integer
toSigned w i
    | i >= 2^(w-1) = i - 2^w
    | otherwise = i

toSInt :: MLIRInt t => t a -> Integer
toSInt = reprVal

toUInt :: MLIRInt t => t a -> Integer
toUInt v = toUnsigned (iTypeWidth v) (reprVal v)

minSigned :: Int -> Integer
minSigned w = if w == 1 then -1 else (-2)^(w-1)

minUnsigned :: Int -> Integer
minUnsigned _ = 0

maxSigned :: Int -> Integer
maxSigned w = if w == 1 then 0 else 2^(w-1) - 1

maxUnsigned :: Int -> Integer
maxUnsigned w = 2^w - 1

-- TODO: THE BELOW IS ONLY NEEDED IF WE ARE SPECIFICALLY DEALING WITH UNSIGNED OPERATIONS
-- OTHERWISE WE DON'T HAVE TO DO THE CONVERSION
-- convert fn to twos complement signed representation
as2cOp1 :: (Integer -> Integer) -> Int -> Integer -> Integer
as2cOp1 op w i = toSigned w $ op (toUnsigned w i) `mod` 2^w

as2cOp2 :: (Integer -> Integer -> Integer) -> Int -> Integer -> Integer -> Integer
as2cOp2 op w i1 i2 = toSigned w $ (toUnsigned w i1 `op` toUnsigned w i2) `mod` 2^w

wrapAround :: Int -> Integer -> Integer
wrapAround w i = toSigned w $ toUnsigned w i `mod` 2^w

-- custom fns 
divSigned :: Int -> Integer -> Integer -> Integer
divSigned _ i1 i2 = i1 `quot` i2

floorDivSigned :: Int -> Integer -> Integer -> Integer
floorDivSigned _ i1 i2 = i1 `div` i2

ceilDivSigned :: Int -> Integer -> Integer -> Integer
ceilDivSigned _ i1 i2 = -((-i1) `div` i2)

remSigned :: Int -> Integer -> Integer -> Integer
remSigned _ i1 i2 = i1 `rem` i2

divUnsigned :: Int -> Integer -> Integer -> Integer
divUnsigned w i1 i2 = toSigned w $ toUnsigned w i1 `quot` toUnsigned w i2

ceilDivUnsigned :: Int -> Integer -> Integer -> Integer
ceilDivUnsigned w i1 i2 = toSigned w $ -((-toUnsigned w i1) `div` toUnsigned w i2)

remUnsigned :: Int -> Integer -> Integer -> Integer
remUnsigned w i1 i2 = toSigned w $ toUnsigned w i1 `rem` toUnsigned w i2

-- wraparound needed: since values get bigger by shifting left, may go beyond 2^(w-1)
shiftLeft :: Int -> Integer -> Integer -> Integer
shiftLeft w i1 i2 = wrapAround w $ i1 `shiftL` fromInteger i2

shiftRightSigned :: Int -> Integer -> Integer -> Integer
shiftRightSigned _ i1 i2 = i1 `shiftR` fromInteger i2

shiftRightUnsigned :: Int -> Integer -> Integer -> Integer
shiftRightUnsigned w i1 i2 = toSigned w $ toUnsigned w i1 `shiftR` fromInteger i2

divisionOp :: (Int -> Integer -> Integer -> a) -> Int -> Integer -> Integer -> Failable a
divisionOp op w i1 i2 =
    if i2 == 0 then
        Left $ "div: division by zero: attempted " ++ show i1 ++ " / " ++ show i2
    else
        Right $ op w i1 i2

divsiOp :: (Int -> Integer -> Integer -> Integer) -> Int -> Integer -> Integer -> Failable Integer
divsiOp divFn w i1 i2 =
    if i1 == minSigned w && i2 == -1 then
        Left $ "divsi: overflow in division, attempted minSigned / -1 (for width "
            ++ show w ++ ": " ++ show i1 ++ " / " ++ show i2 ++ ")"
    else
        toSigned w <$> divisionOp divFn w i1 i2
        -- toSigned is needed to bring number back into canonical representation
        -- in the case of x : i1 / x : i1 (see divsi / cmpi bug in test/Semantics.hs)

divuiOp :: (Int -> Integer -> Integer -> Integer) -> Int -> Integer -> Integer -> Failable Integer
divuiOp divFn w i1 i2 = toSigned w <$> divisionOp divFn w i1 i2

lift2 :: MLIRInt t => (Int -> Integer -> Integer -> Integer) -> t a -> t a -> t a
lift2 op i1 i2 = 
    let w = iTypeWidth i1
    in mkInt w $ op w (reprVal i1) (reprVal i2)

lift1 :: MLIRInt t => (Int -> Integer -> Integer) -> t a -> t a
lift1 op i = 
    let w = iTypeWidth i
    in mkInt w $ op w (reprVal i)

lift1' :: MLIRInt t => (Int -> Integer -> b) -> t a -> b
lift1' op i = op (iTypeWidth i) (reprVal i)

-- lift widthed Integer functions into MLIRInt
-- up to caller to ensure that the two ints have the same width, and that there aren't errors
liftIntF2 :: MLIRInt t => (Int -> Integer -> Integer -> Integer) -> t a -> t a -> Failable (t a)
liftIntF2 op i1 i2 
    | iTypeWidth i1 == iTypeWidth i2 = Right $ lift2 op i1 i2
    | otherwise = Left "liftIntF2: expected LHS and RHS integer type/widths to match."

liftIntFF2 :: MLIRInt t => (Int -> Integer -> Integer -> Failable Integer) -> t a -> t a -> Failable (t a)
liftIntFF2 op i1 i2
    | iTypeWidth i1 == iTypeWidth i2 = 
        let w1 = iTypeWidth i1
        in mkInt w1 <$> op w1 (reprVal i1) (reprVal i2)
    | otherwise = Left "liftIntFF2: expected LHS and RHS integer type/widths to match."

-- invariant: IntImpl represents signed integers
instance Ord (IntImpl a) where
    compare :: IntImpl a -> IntImpl a -> Ordering
    compare i1 i2 = compare (toSInt @IntImpl @a i1) (toSInt @IntImpl @a i2)
    -- maybe a better impl is
    -- compare i1 i2 = compare (reprVal i1) (reprVal i2)
instance Num (IntImpl a) where
    (+) :: IntImpl a -> IntImpl a -> IntImpl a
    (+) = lift2 $ as2cOp2 $ (+) @Integer
    (*) :: IntImpl a -> IntImpl a -> IntImpl a
    (*) = lift2 $ as2cOp2 $ (*) @Integer
    (-) :: IntImpl a -> IntImpl a -> IntImpl a
    (-) = lift2 $ as2cOp2 $ (-) @Integer
    abs :: IntImpl a -> IntImpl a
    abs (IntImpl w v) = IntImpl w (abs v)
    signum :: IntImpl a -> IntImpl a
    signum (IntImpl w v) = IntImpl w (signum v)
    fromInteger :: Integer -> IntImpl a
    fromInteger = IntImpl 64

instance Enum (IntImpl a) where
    toEnum :: Int -> IntImpl a
    toEnum = IntImpl 64 . toInteger
    fromEnum :: IntImpl a -> Int
    fromEnum (IntImpl _ i) = fromInteger i
instance Real (IntImpl a) where
    toRational :: IntImpl a -> Rational
    toRational (IntImpl _ i) = toRational i
instance Integral (IntImpl a) where
    toInteger :: IntImpl a -> Integer
    toInteger (IntImpl _ i) = i
    quotRem :: IntImpl a -> IntImpl a -> (IntImpl a, IntImpl a)
    quotRem (IntImpl w1 v1) (IntImpl w2 v2)
        | w1 == w2 = (IntImpl w1 (v1 `quot` v2), IntImpl w1 (v1 `rem` v2))
        | otherwise = error "width mismatch in division."

instance ShowMLIR (IntImpl a) where
    showMlir _ (IntImpl w i) = show i ++ " : i" ++ show w

instance Printable (IntImpl a) where
    printVal :: IntImpl a -> String
    printVal (IntImpl 1 (-1)) = show (1 :: Integer)
    printVal (IntImpl _ v) = show v

instance Eq1 IntImpl where
    liftEq :: (a -> b -> Bool) -> IntImpl a -> IntImpl b -> Bool
    liftEq _ (IntImpl w1 i1) (IntImpl w2 i2) = w1 == w2 && i1 == i2

instance PartialOrder (IntImpl a) where
    comparable :: IntImpl a -> IntImpl a -> Bool
    comparable (IntImpl w1 _) (IntImpl w2 _) = w1 == w2
    (#<=) :: IntImpl a -> IntImpl a -> Bool
    (#<=) (IntImpl _ i1) (IntImpl _ i2) = i1 <= i2
instance Lattice (IntImpl a) where
    join :: IntImpl a -> IntImpl a -> IntImpl a
    join (IntImpl w1 i1) (IntImpl w2 i2)
        | w1 == w2 = IntImpl w1 (max i1 i2)
        | otherwise = error "join: width mismatch."
    meet :: IntImpl a -> IntImpl a -> IntImpl a
    meet (IntImpl w1 i1) (IntImpl w2 i2)
        | w1 == w2 = IntImpl w1 (min i1 i2)
        | otherwise = error "meet: width mismatch."

instance MLIRScf IntImpl where
    if_ :: (Lattice b) => IntImpl () -> (() -> m [b]) -> (() -> m [b]) -> m [b]
    if_ cond ifBranch elseBranch = do
        if iEq cond (true @IntImpl) then ifBranch () else elseBranch ()