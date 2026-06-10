{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE DataKinds #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE PolyKinds #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE TypeOperators #-}
{-# LANGUAGE TypeFamilies #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE QuasiQuotes #-}
{-# OPTIONS_GHC -Wall #-}

module Interpreter.ArithFuncScf where

import Test.Tasty
import Test.Tasty.HUnit

import Data.String.QQ

import GenLib
import InterpreterHarness

import Data.Either
import Data.Sum
import Polysemy

type ArithFuncScfValue = MLIRTypes '[IntImpl, IndexImpl, FloatImpl, Poison]

initTestStateArith :: TestState ArithFuncScfValue
initTestStateArith = initTestState @ArithFuncScfValue

interpArithSemTest :: forall tInt tIndex tFloat ts s t (r :: EffectRow) a. (
    t ~ MLIRTypes ts,
    MLIRInt tInt, MLIRFloat tFloat, MLIRIndex tIndex, IndexCast tInt tIndex,
    MLIRScf tInt, MLIRIntBool tIndex tInt, Lattice t,
    '[tInt, tIndex, tFloat] :<: ts, Poisonable t,
    Scoping s, ShowMLIR t, Printable t, HasOStream s, HasSem t s,
    HasFunctionTable [t] (Sem (FunctionEffects String t s) [t]) s, 
    HasBlockCalls [t] (Sem (BlockCallEffects String s) [t]) s,
    Members (BaseEffects String t s) r
    ) => Sem (Vector t : Scf t : Arith t : ArithBool t : ArithCast t :  Debug t : Func t : r) a -> Sem r a
interpArithSemTest =
      interpretFunc
    . interpretDebug
    . interpretArith @tInt @tIndex @tFloat
    . interpretScf @tInt 
    . interpretVector

embedSemTest :: forall t (r :: EffectRow) . (
    Members '[Assignment t, BlockCall t] r)
    => Operation -> Sem (Vector t : Scf t : Arith t : ArithBool t : ArithCast t :  Debug t : Func t : r) [t]
embedSemTest = toSem @(Func t) embedSemTest
                $ toSem @(Vector t) embedSemTest
                $ toSem @(Scf t) embedSemTest
                $ embedArith embedSemTest
                $ toSem @(Debug t) embedSemTest unrecognizedOp

computeSemTest :: forall tInt tIndex tFloat t ts s . (
    t ~ MLIRTypes ts,
    MLIRInt tInt, MLIRFloat tFloat, MLIRIndex tIndex, IndexCast tInt tIndex,
    MLIRScf tInt, MLIRIntBool tIndex tInt, Lattice t,
    '[tInt, tIndex, tFloat] :<: ts, Poisonable t,
    Scoping s, ShowMLIR t, HasFunctionTable [t] (Sem (FunctionEffects String t s) [t]) s,
    Printable t, HasOStream s, HasSem t s, HasBlockCalls [t] (Sem (BlockCallEffects String s) [t]) s)
    => MOperation -> s -> SemOutput s
computeSemTest mop s' = SemOutput (runMOpStateWriter @String @t (interpArithSemTest @tInt @tIndex @tFloat) embedSemTest mop s')

computeArithSemTest :: MOperation -> TestState ArithFuncScfValue -> SemOutput (TestState ArithFuncScfValue)
computeArithSemTest = computeSemTest @IntImpl @IndexImpl @FloatImpl @ArithFuncScfValue

arithSemanticsTests :: TestTree
arithSemanticsTests = testGroup "tests for the semantics framework" [
    let mul2MainFn :: Operation
        mul2MainFn = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 5 : i64} : () -> i64
                %1 = "func.call"(%0) {callee = @mul2} : (i64) -> i64
                "vector.print"(%1) : (i64) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        mul2CalcFn :: Operation
        mul2CalcFn = fromEither $ parseMlirOp [s|
            "func.func"() <{sym_name = "mul2", function_type = (i64) -> (i64)}> ({
            ^entry(%2 : i64):
                %3 = "arith.constant"() {value = 2 : i64} : () -> i64
                %4 = "arith.muli"(%2, %3) : (i64, i64) -> i64
                // "debug.error_env"() : () -> ()
                "func.return"(%4) : (i64) -> ()
            }) : () -> ()
            |]
        semOut =
            computeArithSemTest (Single mul2CalcFn) initTestStateArith >>=
            computeArithSemTest (Single mul2MainFn)
    in testCase "mul2SemTest" $
        assertEqual "function semantics: multiplication "
        "10\n"
        (runMain $ getState semOut),

    let extsiOn1 :: Operation
        extsiOn1 = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 1 : i1} : () -> i1
                %1 = "arith.extsi"(%0) : (i1) -> i16
                "vector.print"(%0) : (i1) -> ()
                "vector.print"(%1) : (i16) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single extsiOn1) initTestStateArith
    in testCase "extsi on 1 : i1" $
        assertEqual "extsi(1: i1) = -1 : i16"
        "1\n-1\n"
        (runMain $ getState semOut),

    let extuiOn1I1 :: Operation
        extuiOn1I1 = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = true} : () -> i1
                %1 = "arith.extui"(%0) : (i1) -> (i64)
                "vector.print"(%0) : (i1) -> ()
                "vector.print"(%1) : (i64) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single extuiOn1I1) initTestStateArith
    in testCase "extui should extend i1 with 0 bits not 1s" $
        assertEqual "extui(1 : i1) = 1 : i64"
        "1\n1\n"
        (runMain $ getState semOut),

    let trunciI16ToI8 :: Operation
        trunciI16ToI8 = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 20194 : i16} : () -> i16
                %1 = "arith.trunci"(%0) : (i16) -> (i8)
                "vector.print"(%0) : (i16) -> ()
                "vector.print"(%1) : (i8) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single trunciI16ToI8) initTestStateArith
    in testCase "trunci on 20194 : i16" $
        assertEqual "trunci(20194 : i16) = -30 : i8"
        "20194\n-30\n"
        (runMain $ getState semOut),

    let zeroPlusOneOnI1 :: Operation -- can be property (addition zero law)
        zeroPlusOneOnI1 = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 0 : i1} : () -> i1
                %1 = "arith.constant"() {value = 1 : i1} : () -> i1
                %2 = "arith.constant"() {value = -1 : i1} : () -> i1
                "vector.print"(%2) : (i1) -> ()
                %3 = "arith.addi"(%0, %1) : (i1, i1) -> i1
                "vector.print"(%3) : (i1) -> ()
                %4 = "arith.addi"(%0, %2) : (i1, i1) -> i1
                "vector.print"(%4) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single zeroPlusOneOnI1) initTestStateArith
    in testCase "addi on i1" $
        assertEqual "addi(0, 1) : i1 = 1 : i1; addi(0, -1) : i1 = 1"
        "1\n1\n1\n"
        (runMain $ getState semOut),

    let i1Printing :: Operation
        i1Printing = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 0 : i1} : () -> i1
                %1 = "arith.constant"() {value = 1 : i1} : () -> i1
                %2 = "arith.constant"() {value = -1 : i1} : () -> i1
                "vector.print"(%0) : (i1) -> ()
                "vector.print"(%1) : (i1) -> ()
                "vector.print"(%2) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single i1Printing) initTestStateArith
    in testCase "printing i1 values" $
        assertEqual "print(0 : i1) = '0'; print(1 : i1) = '1'; print(-1 : i1) = '1'"
        "0\n1\n1\n"
        (runMain $ getState semOut),

    let largestIndex :: Integer -- can be property
        largestIndex = 2^(64 :: Integer) - 1
        indexConstants :: Operation
        indexConstants = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 0 : index} : () -> index
                %1 = "arith.constant"() {value = 1 : index} : () -> index
                %2 = "arith.constant"() {value = -1 : index} : () -> index
                "vector.print"(%0) : (index) -> ()
                "vector.print"(%1) : (index) -> ()
                "vector.print"(%2) : (index) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single indexConstants) initTestStateArith
    in testCase "printing index values" $
        assertEqual "print(0 : index) = '0'; print(1 : index) = '1'; print(-1 : index) = '2^w - 1'"
        ("0\n1\n" ++ show largestIndex ++ "\n")
        (runMain $ getState semOut),

    let largestIndex :: Integer -- can be property
        largestIndex = 2^indexWidth - 1
        indexConstants :: Operation
        indexConstants = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = -1 : i32} : () -> i32
                %1 = "arith.index_cast"(%0) : (i32) -> index
                "vector.print"(%0) : (index) -> ()
                "vector.print"(%1) : (index) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single indexConstants) initTestStateArith
    in testCase "index casting of -1 : i32 -> 2^64 - 1" $
        assertEqual "index_cast(-1 : i32) = 2^64 - 1;"
        ("-1\n" ++ show largestIndex ++ "\n")
        (runMain $ getState semOut),

    let maxIndex :: Integer
        maxIndex = 2^indexWidth - 1
    in testCase "index casting of -1 : i32 -> 2^64 - 1" $
        assertEqual "index_cast(-1 : i32) = 2^64 - 1;"
        (show maxIndex)
        (printVal $ indexCast_IntToIndex @IntImpl @IndexImpl (IntImpl 32 (-1) :: IntImpl ())),

    let maxI32 :: Integer
        maxI32 = 2^(32 :: Integer) - 1
        maxIndex :: Integer
        maxIndex = 2^indexWidth - 1
        indexCastuiAndSi :: Operation
        indexCastuiAndSi = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = -1 : i32} : () -> i32
                %1 = "arith.index_cast"(%0) : (i32) -> index
                %2 = "arith.index_castui"(%0) : (i32) -> index
                "vector.print"(%0) : (i32) -> ()
                "vector.print"(%1) : (index) -> ()
                "vector.print"(%2) : (index) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single indexCastuiAndSi) initTestStateArith
    in testCase "casting to index, ui or not" $
        assertEqual "-1 : i32; index_cast(-1 : i32) = 2^64 - 1; index_castui(-1 : i32) = 2^32 - 1"
        ("-1\n" ++ show maxIndex ++ "\n" ++ show maxI32 ++ "\n")
        (runMain $ getState semOut),

    let indexCastAfterConversion :: Operation -- can be property
        indexCastAfterConversion = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value=15608 : i32} : () -> (i32) 
                %1 = "arith.constant"() {value=-9705694 : i64} : () -> (i64)
                %2 = "arith.index_cast"(%0) : (i32) -> (index) // small positive num
                %3 = "arith.index_cast"(%1) : (i64) -> (index) // large positive num
                %4 = "arith.cmpi"(%3, %2) {predicate=2 : i64} : (index, index) -> (i1) // %1 `slt` %0 => true
                // ^ TODO: cmpi outputs i1 which is not a part of the index function.
                // should be a separate effect and handled accordingly.
                "vector.print"(%4) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single indexCastAfterConversion) initTestStateArith
    in testCase "index should be represented as unsigned ints, and reflected through comparison" $
        assertEqual "index_cast(x) `slt` index_cast(y) == x `slt` y"
        "1\n"
        (runMain $ getState semOut),

    let indexCastAfterConversion :: Operation -- can be property
        indexCastAfterConversion = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %1 = "arith.constant"() {value=-1 : i64} : () -> (i64)
                %2 = "arith.constant"() {value=2 : index} : () -> (index)
                %3 = "arith.addi"(%2, %2) : (index, index) -> (index)
                %4 = "arith.addi"(%1, %1) : (i64, i64) -> (i64)
                "vector.print"(%3) : (index) -> ()
                "vector.print"(%4) : (i64) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single indexCastAfterConversion) initTestStateArith
    in testCase "mixing addition on ints and indices in the same function" $
        assertEqual "addi(2, 2) = 4 : index; addi(-1, -1) = -2 : i64"
        "4\n-2\n"
        (runMain $ getState semOut),

    let indexConstantsRepresentation :: Operation
        indexConstantsRepresentation = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                // %616=18446744073709551615
                %616 = "arith.constant"() {value=-1 : index} : () -> (index)
                %856 = "arith.constant"() {value=63 : index} : () -> (index)
                %864 = "arith.constant"() {value=0 : index} : () -> (index)
                "vector.print"(%616) : (index) -> ()
                "vector.print"(%856) : (index) -> ()
                "vector.print"(%864) : (index) -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single indexConstantsRepresentation) initTestStateArith
    in testCase "index constants are printed as unsigned" $
        assertEqual "print(constant(x)) = toUnsigned x"
        "18446744073709551615\n63\n0\n"
        (runMain $ getState semOut),

    let indexComparisonBug :: Operation -- can be property
        indexComparisonBug = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %279 = "arith.constant"() {value=0 : index} : () -> (index)
                %465 = "arith.constant"() {value=9223372036854775808 : index} : () -> (index)
                %501 = "arith.cmpi"(%279, %465) {predicate=6 : i64} : (index, index) -> (i1)
                "vector.print"(%501) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single indexComparisonBug) initTestStateArith
    in testCase "index comparison bug" $
        assertEqual "0 `ult` 2^63 = true"
        "1\n"
        (runMain $ getState semOut),

    let shiftPastEndIsPoison :: Operation -- can be property
        shiftPastEndIsPoison = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = -1 : i32} : () -> i32
                %1 = "arith.constant"() {value = 33 : i32} : () -> i32
                %2 = "arith.constant"() {value = 32 : i32} : () -> i32
                %3 = "arith.constant"() {value = 31 : i32} : () -> i32
                %4 = "arith.constant"() {value = 1 : i32} : () -> i32
                %5 = "arith.constant"() {value = 2 : i32} : () -> i32
                %6 = "arith.shli"(%4, %0) : (i32, i32) -> i32   // poison = shli 1 -1
                %7 = "arith.shrui"(%4, %1) : (i32, i32) -> i32  // poison = shrui 1 33
                %8 = "arith.shrsi"(%4, %2) : (i32, i32) -> i32  // poison = shrsi 1 32
                %9 = "arith.shli"(%5, %4) : (i32, i32) -> i32   // 4 = shli 2 1
                %10 = "arith.shrui"(%5, %4) : (i32, i32) -> i32 // 1 = shrui 2 1
                %11 = "arith.shrsi"(%5, %4) : (i32, i32) -> i32 // 1 = shrsi 2 1
                "vector.print"(%6) : (i32) -> ()
                "vector.print"(%7) : (i32) -> ()
                "vector.print"(%8) : (i32) -> ()
                "vector.print"(%9) : (i32) -> ()
                "vector.print"(%10) : (i32) -> ()
                "vector.print"(%11) : (i32) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single shiftPastEndIsPoison) initTestStateArith
    in testCase "shifting past end gives poison; otherwise compute multiplication by powers of 2" $
        assertEqual "shli 1 -1 = poison; shrui 1 33 = poison; shrsi 1 32 = poison; shli 2 1 = 4; shrui 2 1 = 1; shrsi 2 1 = 1"
        "poison\npoison\npoison\n4\n1\n1\n"
        (runMain $ getState semOut),

    let shrsiPreserveSigns :: Operation -- can be property
        shrsiPreserveSigns = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 7 : i8} : () -> i8
                %1 = "arith.constant"() {value = -10 : i8} : () -> i8
                %2 = "arith.shrsi"(%1, %0) : (i8, i8) -> i8   // poison = shli 1 -1
                "vector.print"(%0) : (i8) -> ()
                "vector.print"(%1) : (i8) -> ()
                "vector.print"(%2) : (i8) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single shrsiPreserveSigns) initTestStateArith
    in testCase "shrsi preserves signs" $
        assertEqual "shrsi -10 7 : i8 = -1"
        "7\n-10\n-1\n"
        (runMain $ getState semOut),

    let shiftOnZero :: Operation -- can be property
        shiftOnZero = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 7 : i8} : () -> i8
                %1 = "arith.constant"() {value = -10 : i8} : () -> i8
                %2 = "arith.constant"() {value = 0 : i8} : () -> i8
                %3 = "arith.shrsi"(%0, %2) : (i8, i8) -> i8
                %4 = "arith.shrui"(%1, %2) : (i8, i8) -> i8
                %5 = "arith.shli"(%0, %2) : (i8, i8) -> i8
                "vector.print"(%3) : (i8) -> ()
                "vector.print"(%4) : (i8) -> ()
                "vector.print"(%5) : (i8) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single shiftOnZero) initTestStateArith
    in testCase "shifts on zero is identity" $
        assertEqual "shrsi 7 0 : i8 = 7; shrui -10 0 : i8 = -10; shli 7 0 : i8 = 7"
        "7\n-10\n7\n"
        (runMain $ getState semOut),

    let shiftOnZeroI1NonPoison :: Operation -- can be property
        shiftOnZeroI1NonPoison = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 0 : i1} : () -> i1
                %1 = "arith.shrsi"(%0, %0) : (i1, i1) -> i1
                %2 = "arith.shrui"(%0, %0) : (i1, i1) -> i1
                %3 = "arith.shli"(%0, %0) : (i1, i1) -> i1
                "vector.print"(%1) : (i1) -> ()
                "vector.print"(%2) : (i1) -> ()
                "vector.print"(%3) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single shiftOnZeroI1NonPoison) initTestStateArith
    in testCase "shift by zero : i1 should be non poison" $
        assertEqual "sh{rsi, rui, li} 0 0 : i1 = 0"
        "0\n0\n0\n"
        (runMain $ getState semOut),

    let cmpiUnsigned :: Operation -- can be property
        cmpiUnsigned = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 1 : i8} : () -> i8
                %4 = "arith.cmpi"(%0, %0) {predicate = 6 : i64} : (i8, i8) -> i1 // -- ult
                %5 = "arith.cmpi"(%0, %0) {predicate = 7 : i64} : (i8, i8) -> i1 // -- ule
                %6 = "arith.cmpi"(%0, %0) {predicate = 8 : i64} : (i8, i8) -> i1 // -- ugt
                %7 = "arith.cmpi"(%0, %0) {predicate = 9 : i64} : (i8, i8) -> i1 // -- uge
                "vector.print"(%4) : (i1) -> ()
                "vector.print"(%5) : (i1) -> ()
                "vector.print"(%6) : (i1) -> ()
                "vector.print"(%7) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single cmpiUnsigned) initTestStateArith
    in testCase "cmpi on i8, unsigned flags tests" $
        assertEqual "1 `ult` 1 = false (0); 1 `ule` 1 = true (1); 1 `ugt` 1 = false (0); 1 `uge` 1 = true (1)"
        "0\n1\n0\n1\n"
        (runMain $ getState semOut),

    let shiftLeftValueGoesIntoTheVoid :: Operation
        shiftLeftValueGoesIntoTheVoid = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = -100 : i8} : () -> i8
                %1 = "arith.constant"() {value = 7 : i8} : () -> i8
                %2 = "arith.shli"(%0, %1) : (i8, i8) -> i8
                "vector.print"(%0) : (i8) -> ()
                "vector.print"(%1) : (i8) -> ()
                "vector.print"(%2) : (i8) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single shiftLeftValueGoesIntoTheVoid) initTestStateArith
    in testCase "shli on i8, value goes off into the void (overflow/modulus needed)" $
        assertEqual "shli (-100), 7"
        "-100\n7\n0\n"
        (runMain $ getState semOut),

    let signedComparisonOnI1s :: Operation
        signedComparisonOnI1s = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 0 : i1} : () -> i1
                %1 = "arith.constant"() {value = 1 : i1} : () -> i1
                %2 = "arith.cmpi"(%0, %1) {predicate = 2 : i64} : (i1, i1) -> i1 // slt
                %3 = "arith.cmpi"(%0, %1) {predicate = 3 : i64} : (i1, i1) -> i1 // sle
                %4 = "arith.cmpi"(%0, %1) {predicate = 4 : i64} : (i1, i1) -> i1 // sgt
                %5 = "arith.cmpi"(%0, %1) {predicate = 5 : i64} : (i1, i1) -> i1 // sge
                "vector.print"(%2) : (i1) -> ()
                "vector.print"(%3) : (i1) -> ()
                "vector.print"(%4) : (i1) -> ()
                "vector.print"(%5) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single signedComparisonOnI1s) initTestStateArith
    in testCase "signed comparisons on i1s" $
        assertEqual "slt 0 1 = false, sle 0 1 = false, sgt 0 1 = true, sge 0 1 = true"
        "0\n0\n1\n1\n"
        (runMain $ getState semOut),

    let shiftBy1I1IsPoison :: Operation -- property
        shiftBy1I1IsPoison = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 0 : i1} : () -> i1
                %1 = "arith.constant"() {value = 1 : i1} : () -> i1
                %2 = "arith.shrsi"(%0, %1) : (i1, i1) -> i1
                %3 = "arith.shrui"(%0, %1) : (i1, i1) -> i1
                %4 = "arith.shli"(%0, %1) : (i1, i1) -> i1
                "vector.print"(%2) : (i1) -> ()
                "vector.print"(%3) : (i1) -> ()
                "vector.print"(%4) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single shiftBy1I1IsPoison) initTestStateArith
    in testCase "shrsi/shrui/shli by 1 : i1 is poison, because 1 >= bitwidth == 1" $
        assertEqual "on i1: sh{rsi, rui, li} x, 1 == poison"
        "poison\npoison\npoison\n"
        (runMain $ getState semOut),

    let ifStmtOutput :: Operation
        ifStmtOutput = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 68 : i8} : () -> i8
                %1 = "arith.constant"() {value = -97 : i8} : () -> i8
                %2 = "arith.constant"() {value = 1 : i8} : () -> i8
                %3 = "arith.constant"() {value = 0 : i1} : () -> i1
                %4 = "scf.if"(%3) ({
                        %5 = "arith.divsi"(%1, %2) : (i8, i8) -> i8
                        "scf.yield"(%5) : (i8) -> ()
                    }, {
                        %6 = "arith.constant"() {value = -1 : i8} : () -> i8
                        %7 = "arith.constant"() {value = -128 : i8} : () -> i8
                        %8 = "arith.cmpi"(%0, %6) {predicate = 0 : i64} : (i8, i8) -> i1
                        %9 = "arith.cmpi"(%1, %7) {predicate = 0 : i64} : (i8, i8) -> i1
                        %10 = "arith.andi"(%8, %9) : (i1, i1) -> i1
                        %11 = "scf.if"(%10) ({
                                %12 = "arith.divsi"(%1, %2) : (i8, i8) -> i8
                                "scf.yield"(%12) : (i8) -> ()
                            }, {
                                %13 = "arith.divsi"(%1, %0) : (i8, i8) -> i8
                                "scf.yield"(%13) : (i8) -> ()
                            }) : (i1) -> i8
                        "scf.yield"(%11) : (i1) -> ()
                    }) : (i1) -> i8
                "vector.print"(%4) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single ifStmtOutput) initTestStateArith
    in testCase "output of the above code should be -1 (kept so have a nice sample to copy/paste from)" $
        assertEqual "exec code == -1"
        "-1\n"
        (runMain $ getState semOut),

    let divsiRoundTowardsZero :: Operation
        divsiRoundTowardsZero = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 68 : i8} : () -> i8
                %1 = "arith.constant"() {value = -97 : i8} : () -> i8
                %2 = "arith.divsi"(%1, %0) : (i8, i8) -> i8
                "vector.print"(%2) : (i8) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single divsiRoundTowardsZero) initTestStateArith
    in testCase "divsi should round towards zero (rather than -infinity)" $
        assertEqual "divsi -97 68 = -1"
        "-1\n"
        (runMain $ getState semOut),

    let sge0And1IsTrue :: Operation
        sge0And1IsTrue = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 0 : i1} : () -> i1
                %1 = "arith.constant"() {value = 1 : i1} : () -> i1
                %2 = "arith.constant"() {value = -1 : i1} : () -> i1
                %5 = "arith.cmpi"(%0, %1) {predicate = 5 : i64} : (i1, i1) -> i1
                %6 = "arith.cmpi"(%0, %2) {predicate = 5 : i64} : (i1, i1) -> i1
                "vector.print"(%5) : (i1) -> ()
                "vector.print"(%6) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeArithSemTest (Single sge0And1IsTrue) initTestStateArith
    in testCase "sge 0 -1, sge 0 1, should be true" $
        assertEqual "sge 0 -1 == sge 0 1 == true (1)"
        "1\n1\n"
        (runMain $ getState semOut),

    -- the below is actually UB
    -- let divsiI1SignedRepr :: Operation
    --     divsiI1SignedRepr = parseOp [s|
    --         "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
    --             %0 = "arith.constant"() {value=0 : i1} : () -> (i1)
    --             %1 = "arith.constant"() {value=1 : i1} : () -> (i1)
    --             %2 = "arith.divsi"(%1, %1) : (i1, i1) -> (i1)
    --             "vector.print"() {stringLiteral = "%2="} : () -> ()
    --             "vector.print"(%2) : (i1) -> ()
    --             %3 = "arith.cmpi"(%0, %2) {predicate=5 : i64} : (i1, i1) -> (i1) // sge
    --             "vector.print"() {stringLiteral = "%3="} : () -> ()
    --             "vector.print"(%3) : (i1) -> ()
    --             "func.return"() : () -> ()
    --         }) : () -> ()
    --     |]
    -- in testCase "divsi should output signed representation, e.g. in the case of i1" $
    --     assertEqual "repr (divsi (x : i1) (x : i1)) = -1 (not represented as 1)"
    --     "%2=1\n%3=1\n"
    --     (runMain $ getState $ computeArithSemTest (Single divsiI1SignedRepr) initTestStateArith),

    let adduiExtendedI1 :: Operation
        adduiExtendedI1 = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %1, %2 = "arith.addui_extended"(%0, %0) : (i1, i1) -> (i1, i1)
                "vector.print"(%1) : (i1) -> ()
                "vector.print"(%2) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
    in testCase "addui_extended on i1" $
        assertEqual "addui_extended 1 1 : i1 = 0, 1"
        "0\n1\n"
        (runMain $ getState $ computeArithSemTest (Single adduiExtendedI1) initTestStateArith),

    let adduiExtendedOverflowBitIsN1 :: Operation
        adduiExtendedOverflowBitIsN1 = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %49 = "arith.constant"() {value=-16433886 : i64} : () -> (i64)
                %62, %63 = "arith.addui_extended"(%49, %49) : (i64, i64) -> (i64, i1) // sge 
                %140 = "arith.constant"() {value=0 : i1} : () -> (i1)
                %218 = "arith.cmpi"(%63, %140) {predicate=5 : i64} : (i1, i1) -> (i1)
                "vector.print"(%218) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
    in testCase "addui_extended overflow bit is treated as -1" $
        assertEqual "addui_extended -1633386 -1643386 = ... 1 (overflow because negative numbers are large positive numbers)"
        "0\n"
        (runMain $ getState $ computeArithSemTest (Single adduiExtendedOverflowBitIsN1) initTestStateArith),

    let mulsiExtendedOnI1 :: Operation
        mulsiExtendedOnI1 = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %483 = "arith.constant"() {value=1 : i1} : () -> (i1)
                %684, %685 = "arith.mulsi_extended"(%483, %483) : (i1, i1) -> (i1, i1)
                "vector.print"(%684) : (i1) -> ()
                "vector.print"(%685) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
    in testCase "mulsi_extended on i1, tests for overflow bit" $
        assertEqual "mulsi_extended 1, 1 : i1 = (1, 0)"
        "1\n0\n"
        (runMain $ getState $ computeArithSemTest (Single mulsiExtendedOnI1) initTestStateArith),

    let mulsimuluiExtendedOverflows :: Operation
        mulsimuluiExtendedOverflows = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %1 = "arith.constant"() {value=-100 : i8} : () -> (i8)
                %2, %3 = "arith.mulsi_extended"(%1, %1) : (i8, i8) -> (i8, i8)
                "vector.print"(%2) : (i1) -> ()
                "vector.print"(%3) : (i1) -> ()
                %4, %5 = "arith.mului_extended"(%1, %1) : (i8, i8) -> (i8, i8)
                "vector.print"(%4) : (i1) -> ()
                "vector.print"(%5) : (i1) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
    in testCase "mulsi and mului extended versions, with overflow" $
        assertEqual "mulsi_extended -100, -100 : i8 = (16, 39); mului_extended -100, -100 : i8 = (16, 95)"
        "16\n39\n16\n95\n"
        (runMain $ getState $ computeArithSemTest (Single mulsimuluiExtendedOverflows) initTestStateArith),

    let indexCastuiDowncast :: Operation
        indexCastuiDowncast = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value=11277513 : index} : () -> (index)
                %1 = "arith.index_castui"(%0) : (index) -> (i3)
                "vector.print"(%1) : (i3) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
    in testCase "index_castui casting down truncates bits" $
        assertEqual "index_castui 11277513 = 1 : i3"
        "1\n"
        (runMain $ getState $ computeArithSemTest (Single indexCastuiDowncast) initTestStateArith),

    let indexCastDowncast :: Operation
        indexCastDowncast = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value=18446744073709547854 : index} : () -> (index)
                %1 = "arith.index_cast"(%0) : (index) -> (i12)
                "vector.print"(%1) : (i12) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
    in testCase "index_cast casting down truncates bits" $
        assertEqual "index_cast 18446744073709547854 = 334 : i12"
        "334\n"
        (runMain $ getState $ computeArithSemTest (Single indexCastDowncast) initTestStateArith),

    let remsiPrintZero :: Operation -- property
        remsiPrintZero = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %1 = "arith.constant"() {value = -1 : i8} : () -> i8
                %2 = "arith.constant"() {value = -128 : i8} : () -> i8
                %3 = "arith.remsi"(%2, %1) : (i8, i8) -> i8
                "vector.print"(%1) : (i8) -> ()
                "vector.print"(%2) : (i8) -> ()
                "vector.print"(%3) : (i8) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
    in testCase "remsi minInt -1 = 0" $
        assertEqual "remsi -2^(w-1) -1 = 0"
        "-1\n-128\n0\n"
        (runMain $ getState $ computeArithSemTest (Single remsiPrintZero) initTestStateArith),

    let ceildivsiKeepSigns :: Operation -- property
        ceildivsiKeepSigns = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %92 = "arith.constant"() {value=7 : i8} : () -> (i8)
                %95 = "arith.constant"() {value=-128 : i8} : () -> (i8)
                %130 = "arith.ceildivsi"(%95, %92) : (i8, i8) -> (i8)
                "vector.print"(%130) : (i8) -> ()
            }) : () -> ()
        |]
    in testCase "ceildivsi should keep signs" $
        assertEqual "forall w, y. (w > 0, y > 0) => -2^w `ceildiv` y : i_w < 0"
        "-18\n"
        (runMain $ getState $ computeArithSemTest (Single ceildivsiKeepSigns) initTestStateArith),

    let c0 :: Operation -- property
        c0 = parseOp [s|
            "func.func"() <{function_type = () -> i64, sym_name = "c0"}> ({
                %0 = "arith.constant"() <{value = 100 : i64}> : () -> i64
                "func.return"(%0) : (i64) -> ()
            }) : () -> ()
        |]
        indexCastAndBackThroughFunction :: Operation
        indexCastAndBackThroughFunction = parseOp [s|
            "func.func"() <{function_type = () -> (), sym_name = "main"}> ({
                %9 = "arith.constant"() <{value = 100 : i64}> : () -> i64
                %0 = "func.call"() <{callee = @c0}> : () -> i64
                %1 = "arith.muli"(%9, %0) : (i64, i64) -> i64
                %2 = "arith.index_castui"(%1) : (i64) -> index
                %3 = "arith.index_castui"(%2) : (index) -> i8
                %4 = "arith.index_castui"(%3) : (i8) -> index
                "vector.print"() <{stringLiteral = "%9="}> : () -> ()
                "vector.print"(%9) : (i64) -> ()
                "vector.print"() <{stringLiteral = "%0="}> : () -> ()
                "vector.print"(%0) : (i64) -> ()
                "vector.print"() <{stringLiteral = "%1="}> : () -> ()
                "vector.print"(%1) : (i64) -> ()
                "vector.print"() <{stringLiteral = "%2="}> : () -> ()
                "vector.print"(%2) : (index) -> ()
                "vector.print"() <{stringLiteral = "%3="}> : () -> ()
                "vector.print"(%3) : (i8) -> ()
                "vector.print"() <{stringLiteral = "%4="}> : () -> ()
                "vector.print"(%4) : (index) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
        semOut =
            computeArithSemTest (Single c0) initTestStateArith >>=
            computeArithSemTest (Single indexCastAndBackThroughFunction)
    in testCase "Truncating casts round-trip should preserve truncation" $
        assertEqual "forall ib < ia, a > max_val(ib). b = index_castui a : ia to ib; print (index_castui b : ib to ia) == print(index_castui a : ia to ib)"
        "%9=100\n%0=100\n%1=10000\n%2=10000\n%3=16\n%4=16\n"
        (runMain $ getState semOut),

    let isolatedFromAbove :: Operation
        isolatedFromAbove = parseOp [s|
            "func.func"() <{function_type = () -> (), sym_name = "main"}> ({
                %9 = "arith.constant"() <{value = 100 : i64}> : () -> i64
                %0 = "func.func"() <{function_type = () -> (), sym_name = "inner"}> ({
                    %1 = "arith.constant"() <{value = 100 : i64}> : () -> i64
                    %2 = "arith.addi"(%1, %9) : (i64, i64) -> i64
                    "func.return"(%2) : (i64) -> ()
                }) : () -> ()
                %2 = "func.call"() <{callee = @inner}> : () -> i64
                "vector.print"(%2) : (i64) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
        semOut = computeArithSemTest (Single isolatedFromAbove) initTestStateArith
    in testCase "functions should error if tries to access variables out of scope" $
            assertBool "semantic recorded when accessing variable %9 from inner function."
                (isLeft $ runMainWithError (getState semOut)),

    let funcsOnIndex :: Operation
        funcsOnIndex = parseOp [s|
            "func.func"() <{function_type = () -> (), sym_name = "main"}> ({
                %36 = "arith.constant"() {value=5 : index} : () -> (index)
                %38 = "arith.constant"() {value=3 : i8} : () -> (i8)
                %39 = "arith.maxui"(%38, %38) : (i8, i8) -> (i8)
                %56 = "arith.minui"(%36, %36) : (index, index) -> (index)
                "vector.print"(%56) : (index) -> ()
                "vector.print"(%39) : (i8) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
        semOut = computeArithSemTest (Single funcsOnIndex) initTestStateArith
    in testCase "functions for arith should still work on index/regular int types (mixed)" $
            assertEqual "output should be maxui(3, 3) = 3, minui(5, 5) = 5"
            "5\n3\n"
            (runMain $ getState semOut),

    let andiOnIndex :: Operation
        andiOnIndex = parseOp [s|
            "func.func"() <{function_type = () -> (), sym_name = "main"}> ({
                %163 = "arith.constant"() {value=17884660 : index} : () -> (index)
                %157 = "arith.constant"() {value=11123003 : index} : () -> (index)
                %39 = "arith.andi"(%163, %157) : (index, index) -> (index)
                "vector.print"(%39) : (index) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
        semOut = computeArithSemTest (Single andiOnIndex) initTestStateArith
    in testCase "andi should work on indices" $
            assertEqual "output should be andi(17884660, 11123003) = 41264"
            "41264\n"
            (runMain $ getState semOut),

    let selectOnIndices :: Operation
        selectOnIndices = parseOp [s|
            "func.func"() <{function_type = () -> (), sym_name = "main"}> ({
                %6 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                %1 = "arith.constant"() {value=4 : i8} : () -> (i8)
                %2 = "arith.constant"() {value=5 : i8} : () -> (i8)
                %11 = "arith.constant"() {value=2 : index} : () -> (index)
                %31 = "arith.constant"() {value=3 : index} : () -> (index)
                %32 = "arith.select"(%6, %11, %31) : (i1, index, index) -> (index)
                %3 = "arith.select"(%6, %1, %2) : (i1, i8, i8) -> (i8)
                "vector.print"(%32) : (index) -> ()
                "vector.print"(%3) : (i8) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
        semOut = computeArithSemTest (Single selectOnIndices) initTestStateArith
    in testCase "select should work for indices" $
            assertEqual "output should be select(true, 2, 3) = 2; select(true, 4, 5) = 4"
            "2\n4\n"
            (runMain $ getState semOut),

    let mixedIndexAndIntOps :: Operation
        mixedIndexAndIntOps = parseOp [s|
            "func.func"() <{function_type = () -> (), sym_name = "main"}> ({
                %0 = "arith.constant"() {value=-1 : i1} : () -> (i1)
                %5 = "arith.constant"() {value=1 : index} : () -> (index)
                %6 = "arith.ori"(%0, %0) : (i1, i1) -> (i1)
                %10 = "arith.xori"(%5, %5) : (index, index) -> (index)
                "vector.print"(%6) : (i1) -> ()
                "vector.print"(%10) : (index) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
        |]
        semOut = computeArithSemTest (Single mixedIndexAndIntOps) initTestStateArith
    in testCase "mixing integer and index operations should evaluate correctly" $
            assertEqual "output should be: ori(true, true) = true; xori(1, 1) = 0; "
            "1\n0\n"
            (runMain $ getState semOut),

    let mainFunc :: Operation
        mainFunc = parseOp [s|
            "func.func"() ({
                %0 = "arith.constant"() {value = 5 : index} : () -> index
                %1 = "func.call"() {callee = @get_idx} : () -> index
                %2 : 2 = "arith.addui_extended"(%0, %1) : (index, index) -> (index, i1)
                "vector.print"(%2#0) : (index) -> ()
                "vector.print"(%2#1) : (i1) -> ()
                "func.return"() : () -> ()
            }) {function_type = () -> (), sym_name = "main"} : () -> ()
            |]
        getIdxFunc :: Operation
        getIdxFunc = parseOp [s|
            "func.func"() ({
                %0 = "arith.constant"() {value = 1 : index} : () -> index
                "func.return"(%0) : (index) -> ()
            }) {function_type = () -> index, sym_name = "get_idx"} : () -> ()
            |]
        semOut = computeArithSemTest (Single mainFunc) initTestStateArith >>= computeArithSemTest (Single getIdxFunc)
    in testCase "function should work with indexed variables, over multiple functions with clashing names" $
            assertEqual "5 + 1 = 6, 0 (no overflow)"
            "6\n0\n"
            (runMain $ getState semOut)
    ]