{-# LANGUAGE LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, 
             FlexibleInstances, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE UndecidableInstances #-}


module Semantics.Interpreter.Arith where

import Ast
import Semantics.Interpreter.Base
import Semantics.Interpreter.UB
import Semantics.Embedding.Arith
import Semantics.Embedding.InterpEffects.Assignment

import Polysemy
import Polysemy.Fail
import Constraint (widthOfType)
import Data.Sum
import AstPrinting
import Semantics.Embedding.Base
import Dialect.Builtin

class MLIRFloat t where
    constantf_ :: AttrValue -> t ()
    addf_ :: t () -> t () -> t ()

class (Eq (t ())) => MLIRInt t where
    constanti_ :: AttrValue -> t ()
    addi_ :: t () -> t () -> t ()
    subi_ :: t () -> t () -> t ()
    muli_ :: t () -> t () -> t ()
    mulsiExtended_ :: t () -> t () -> (t (), t ())
    muluiExtended_ :: t () -> t () -> (t (), t ())
    divsi_ :: t () -> t () -> Failable (t ())
    floorDivsi_ :: t () -> t () -> Failable (t ())
    ceilDivsi_ :: t () -> t () -> Failable (t ())
    remsi_ :: t () -> t () -> Failable (t ())
    divui_ :: t () -> t () -> Failable (t ())
    ceilDivui_ :: t () -> t () -> Failable (t ())
    remui_ :: t () -> t () -> Failable (t ())
    extsi_ :: Int -> t () -> t ()
    extui_ :: Int -> t () -> t ()
    trunci_ :: Int -> t () -> t ()
    andi_ :: t () -> t () -> t ()
    ori_ :: t () -> t () -> t ()
    xori_ :: t () -> t () -> t ()
    minui_ :: t () -> t () -> t ()
    maxui_ :: t () -> t () -> t ()
    minsi_ :: t () -> t () -> t ()
    maxsi_ :: t () -> t () -> t ()

    -- equalities on arith int types
    iEq :: t () -> t () -> Bool

    -- constructors
    mkInt :: Int -> Integer -> t a

    -- getters 
    iTypeWidth :: t a -> Int
    reprVal :: t a -> Integer

    zero :: Int -> t ()
    zero w = mkInt w 0

-- requires two types: an integral type, and a type that contains a boolean value (e.g. i1)
class MLIRInt tBool => MLIRIntBool tI tBool where
    adduiExtended_ :: tI () -> tI () -> (tI (), tBool ())
    cmpi_ :: AttrValue -> tI () -> tI () -> tBool ()
    select_ :: tBool () -> a -> a -> a
    shli_ :: tI () -> tI () -> tI ()
    shrsi_ :: tI () -> tI () -> tI ()
    shrui_ :: tI () -> tI () -> tI ()

    -- some constant values for convenience
    false :: tBool ()
    false = zero @tBool 1
    true ::  tBool ()
    true = constanti_ (IntegerAttr (i_ 1) (-1))

-- indices implements int interface too
class MLIRInt t => MLIRIndex t where
    indexVal :: Int -> t ()
    indexVal i = constanti_ (IntegerAttr Index (toInteger i))

class (MLIRInt tI, MLIRIndex tIx) => IndexCast tI tIx where
    indexCast_IntToIndex :: tI () -> tIx ()
    indexCast_IndexToInt :: tIx () -> Int -> tI ()
    indexCastui_IntToIndex :: tI () -> tIx ()
    indexCastui_IndexToInt :: tIx () -> Int -> tI ()

-- if the number is over the bitwidth, then turn it into poison
bitWidthLimited :: forall (r :: EffectRow) tInt tBool ts t. (
    t ~ MLIRTypes ts, MLIRInt tInt, MLIRIntBool tInt tBool,
    '[tInt] :<: ts,
    Poisonable t, Member (Assignment t) r) =>
    tInt () -> tInt () -> t
bitWidthLimited limitedVal actual =
    let valWidth = iTypeWidth limitedVal
        valBitWidth = mkInt valWidth (toInteger valWidth) 
        tUge :: tInt () -> tInt () -> Bool
        tUge x y = cmpi_ @tInt @tBool (IntegerAttr I64 9) x y `iEq` true @tInt @tBool
        tUlt :: tInt () -> tInt () -> Bool
        tUlt x y = cmpi_ @tInt @tBool (IntegerAttr I64 6) x y `iEq` true @tInt @tBool
    in if limitedVal `tUge` valBitWidth ||
          limitedVal `tUlt` zero valWidth then
        poison
    else
        inject actual

assertAllArithHandled :: forall t (r :: EffectRow) a. Sem (Arith t ': r) a -> Sem r a
assertAllArithHandled = interpret $ \case
    assertAllHandled -> error $ "arith: unhandled operation instance: " ++ show assertAllHandled

assertAllArithBoolHandled :: forall t (r :: EffectRow) a. Sem (ArithBool t ': r) a -> Sem r a
assertAllArithBoolHandled = interpret $ \case
    assertAllHandled -> error $ "arith: unhandled operation instance: " ++ show assertAllHandled

-- in this interpreter, we don't check for the following, since we assume the generator
-- will generate valid MLIR (valid MLIR already has these properties):
--  - the number of results, operands, and attributes are correct
--  - the types of the results, operands, and attributes are correct (this also include widths of ints, for instance)
-- we do check, however, for:
--  - runtime errors (e.g. division by zero)
--  - poisons (keep track of when they are poison rather than executing UB)
interpretArith :: forall tInt tIndex tFloat ts t (r :: EffectRow) a.
    (t ~ MLIRTypes ts, Poisonable t, '[tInt, tIndex, tFloat] :<: ts,
    ShowMLIR t, MLIRInt tInt, MLIRIndex tIndex, MLIRFloat tFloat, IndexCast tInt tIndex,
    MLIRIntBool tIndex tInt, MLIRIntBool tInt tInt,
    Members '[Assignment t, Fail] r)
    => Sem (Arith t ': ArithBool t ': ArithCast t ': r) a -> Sem r a
interpretArith =
      interpretArithCast @tInt @tIndex
    . assertAllArithBoolHandled
    . interceptArithBool @tIndex @tInt (== Index)
    . interceptArithBool @tInt @tInt (/= Index)
    . assertAllArithHandled
    . interceptArith @tIndex (== Index)
    . interceptArith @tInt (/= Index)

runOn' :: (Type -> Bool) -> Type -> Sem r a -> Sem r a -> Sem r a
runOn' rightInstance ty orig prog =
    if not (rightInstance ty)
        then orig
        else prog

runOn :: (Type -> Bool) -> Value -> Sem r a -> Sem r a -> Sem r a
runOn rightInstance res = runOn' rightInstance (valType res)

interceptArithBool :: forall tInt tBool ts t (r :: EffectRow) a.
    (t ~ MLIRTypes ts, Poisonable t, '[tInt, tBool] :<: ts,
    ShowMLIR t, MLIRInt tInt, MLIRIntBool tInt tBool,
    Members '[Assignment t, Fail, ArithBool t] r)
    => (Type -> Bool) -> Sem r a -> Sem r a
interceptArithBool rightInstance = intercept $ \case
    Cmpi' [res] iv1 iv2 ["predicate" :^ av] -> runOn rightInstance iv1 (cmpi' [res] iv1 iv2 ["predicate" :^ av]) (
        propagatePoison [res] [valName iv1, valName iv2] $ do
            [v1, v2] <- readValU @tInt @ts [valName iv1, valName iv2]
            res ^:= inject (cmpi_ @tInt @tBool av v1 v2))
    Select [res] c [t, f] -> runOn rightInstance res (select [res] c [t, f]) (
        propagatePoison [res] [valName c] $ do
            -- poison propagation a bit different here:
            -- if `c` is poison, then the whole expr is poison, otherwise
            -- `c` chooses between `t` and `f`
            [vc] <- readValU @tBool @ts [valName c]
            [vt, vf] <- readValU @tInt @ts [t, f]
            res ^:= inject (select_ @tInt @tBool vc vt vf))
    AdduiExtended [res, rbit] [i1, i2] -> runOn rightInstance res (adduiExtended [res, rbit] [i1, i2]) (
        propagatePoison [res, rbit] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            let (resBits, extBit) = adduiExtended_ @tInt @tBool v1 v2
            [res, rbit] ^:=* [inject resBits, inject extBit])
    Shli [res] [i1, i2] -> runOn rightInstance res (shli [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= bitWidthLimited @r @tInt @tBool v2 (shli_ @tInt @tBool v1 v2))
    Shrsi [res] [i1, i2] -> runOn rightInstance res (shrsi [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= bitWidthLimited @r @tInt @tBool v2 (shrsi_ @tInt @tBool v1 v2))
    Shrui [res] [i1, i2] -> runOn rightInstance res (shrui [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= bitWidthLimited @r @tInt @tBool v2 (shrui_ @tInt @tBool v1 v2))
    malformedOp -> error $ "arith: unrecognized operation: " ++ show malformedOp

interceptArith :: forall tInt ts t (r :: EffectRow) a.
    (t ~ MLIRTypes ts, Poisonable t, '[tInt] :<: ts,
    ShowMLIR t, MLIRInt tInt,
    Members '[Assignment t, Fail, Arith t] r)
    => (Type -> Bool) -> Sem r a -> Sem r a
interceptArith rightInstance = intercept $ \case
    Constant [res] ["value" :^ av] -> runOn rightInstance res (constant [res] ["value" :^ av]) (
        res ^:= inject (constanti_ av :: tInt ()))
    Constant [] _ -> return []
    Addi [res] [i1, i2] -> runOn rightInstance res (addi [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= inject (addi_ v1 v2))
    Subi [res] [i1, i2] -> runOn rightInstance res (subi [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= inject (subi_ v1 v2))
    Muli [res] [i1, i2] -> runOn rightInstance res (muli [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= inject (muli_ v1 v2))
    MulsiExtended [rbit, rext] [i1, i2] -> runOn rightInstance rext (mulsiExtended [rbit, rext] [i1, i2]) (
        propagatePoison [rbit, rext] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            let (resBits, extBit) = mulsiExtended_ v1 v2
            [rbit, rext] ^:=* [inject resBits, inject extBit])
    MuluiExtended [rbit, rext] [i1, i2] -> runOn rightInstance rext (muluiExtended [rbit, rext] [i1, i2]) (
        propagatePoison [rbit, rext] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            let (resBits, extBit) = muluiExtended_ v1 v2
            [rbit, rext] ^:=* [inject resBits, inject extBit])
    Divsi [res] [i1, i2] -> runOn rightInstance res (divsi [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:=? (inject <$> divsi_ v1 v2))
    CeilDivsi [res] [i1, i2] -> runOn rightInstance res (ceilDivsi [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:=? (inject <$> ceilDivsi_ v1 v2))
    FloorDivsi [res] [i1, i2] -> runOn rightInstance res (floorDivsi [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:=? (inject <$> floorDivsi_ v1 v2))
    Remsi [res] [i1, i2] -> runOn rightInstance res (remsi [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:=? (inject <$> remsi_ v1 v2))
    Divui [res] [i1, i2] -> runOn rightInstance res (divui [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:=? (inject <$> divui_ v1 v2))
    CeilDivui [res] [i1, i2] -> runOn rightInstance res (ceilDivui [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:=? (inject <$> ceilDivui_ v1 v2))
    Remui [res] [i1, i2] -> runOn rightInstance res (remui [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:=? (inject <$> remui_ v1 v2))
    Extsi [res] [i1] -> runOn rightInstance res (extsi [res] [i1]) (
        propagatePoison [res] [i1] $ do
            [v1] <- readValU @tInt @ts [i1]
            res ^:= inject (extsi_ (widthOfType $ valType res) v1))
    Extui [res] [i1] -> runOn rightInstance res (extui [res] [i1]) (
        propagatePoison [res] [i1] $ do
            [v1] <- readValU @tInt @ts [i1]
            res ^:= inject (extui_ (widthOfType $ valType res) v1))
    Trunci [res] [i1] -> runOn rightInstance res (trunci [res] [i1]) (
        propagatePoison [res] [i1] $ do
            [v1] <- readValU @tInt @ts [i1]
            res ^:= inject (trunci_ (widthOfType $ valType res) v1))
    Andi [res] [i1, i2] -> runOn rightInstance res (andi [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= inject (andi_ v1 v2))
    Ori [res] [i1, i2] -> runOn rightInstance res (ori [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= inject (ori_ v1 v2))
    Xori [res] [i1, i2] -> runOn rightInstance res (xori [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= inject (xori_ v1 v2))
    Minui [res] [i1, i2] -> runOn rightInstance res (minui [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= inject (minui_ v1 v2))
    Maxui [res] [i1, i2] -> runOn rightInstance res (maxui [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= inject (maxui_ v1 v2))
    Minsi [res] [i1, i2] -> runOn rightInstance res (minsi [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= inject (minsi_ v1 v2))
    Maxsi [res] [i1, i2] -> runOn rightInstance res (maxsi [res] [i1, i2]) (
        propagatePoison [res] [i1, i2] $ do
            [v1, v2] <- readValU @tInt @ts [i1, i2]
            res ^:= inject (maxsi_ v1 v2))
    malformedOp -> error $ "interceptArith: unrecognized operation: " ++ show malformedOp

interpretArithCast :: forall tInt tIndex ts t (r :: EffectRow) a.
    (t ~ MLIRTypes ts, Poisonable t, '[tInt, tIndex] :<: ts,
    ShowMLIR t, MLIRInt tInt, MLIRIndex tIndex, IndexCast tInt tIndex,
    Members '[Assignment t, Fail] r)
    => Sem (ArithCast t ': r) a -> Sem r a
interpretArithCast = interpret $ \case
    IndexCast [res] [i1] -> propagatePoison [res] [i1] $ do
        [mV1Int] <- readValS @tInt @ts [i1]
        case mV1Int of
            Just v1 -> res ^:= inject (indexCast_IntToIndex @tInt @tIndex v1)
            Nothing -> do
                [mV1Ix] <- readValS @tIndex @ts [i1]
                case mV1Ix of
                    Just v1 -> res ^:= inject (indexCast_IndexToInt @tInt @tIndex v1 (widthOfType $ valType res))
                    Nothing -> error "indexCast: invalid value type"
    IndexCastui [res] [i1] -> propagatePoison [res] [i1] $ do
        [mV1Int] <- readValS @tInt @ts [i1]
        case mV1Int of
            Just v1 -> res ^:= inject (indexCastui_IntToIndex @tInt @tIndex v1)
            Nothing -> do
                [mV1Ix] <- readValS @tIndex @ts [i1]
                case mV1Ix of
                    Just v1 -> res ^:= inject (indexCast_IndexToInt @tInt @tIndex v1 (widthOfType $ valType res))
                    Nothing -> error "indexCast: invalid value type"
    malformedOp -> error $ "arith: unimplemented operation semantics: " ++ show malformedOp

-- symbolically execute arith operations, with symbolic variables
-- and keep track of symbolic constraints - seems like we just need to reimplement the
-- concrete interpreter with a different interpretation for assignment
interpretArithSym :: forall tInt tFloat ts t (r :: EffectRow) a.
    (t ~ MLIRTypes ts, Poisonable t, '[tInt, tFloat] :<: ts,
    ShowMLIR t, MLIRInt tInt, MLIRFloat tFloat,
    Members '[Assignment t, Fail] r)
    => Sem (Arith t ': r) a -> Sem r a
interpretArithSym = undefined