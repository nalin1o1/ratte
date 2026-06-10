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

module Interpreter.Tensor where

import Test.Tasty
import Test.Tasty.HUnit

import Data.String.QQ

import GenLib
import InterpreterHarness

import Data.Sum
import Polysemy.Writer
import Polysemy.Fail
import Polysemy.State
import Polysemy

type TensorTestValue = MLIRTypes '[IntImpl, IndexImpl, FloatImpl, TensorImpl IntImpl, Poison]

initTestStateTensor :: TestState TensorTestValue
initTestStateTensor = initTestState @TensorTestValue

interpTensorSemTest :: forall tInt tIndex tFloat tIntTensor ts s t (r :: EffectRow) a. (
    t ~ MLIRTypes ts,
    MLIRInt tInt, MLIRFloat tFloat, MLIRIndex tIndex, IndexCast tInt tIndex,
    MLIRScf tInt, MLIRIntBool tIndex tInt, Lattice t,
    MLIRTensor tInt tIntTensor, MLIRTensorConstant tIntTensor,
    '[Poison, tInt, tIndex, tFloat, tIntTensor] :<: ts, Poisonable t, 
    Scoping s, ShowMLIR t, 
    HasFunctionTable [t] (Sem (FunctionEffects String t s) [t]) s, 
    Printable t, HasOStream s, HasSem t s,
    Members '[FunctionTable [t], Assignment t, Scope, State s, Writer String, Fail] r) 
    => Sem (Vector t : Tensor t : Scf t : Arith t : ArithBool t : ArithCast t : Debug t : DynFunc t : Func t : r) a -> Sem r a
interpTensorSemTest = 
      interpretFunc 
    . interpretDynFunc @tInt @tIntTensor
    . interpretDebug 
    . interpretArith @tInt @tIndex @tFloat
    . interpretScf @tInt 
    . interpretTensor @tInt @tIntTensor @tIndex
    . interpretVector

embedSemTest :: forall t (r :: EffectRow) . (
    Members '[Assignment t, BlockCall t] r)
    => Operation -> Sem (Vector t : Tensor t : Scf t : Arith t : ArithBool t : ArithCast t : Debug t : DynFunc t : Func t : r) [t]
embedSemTest = toSem @(Func t) embedSemTest
                $ toSem @(DynFunc t) embedSemTest
                $ toSem @(Vector t) embedSemTest
                $ toSem @(Scf t) embedSemTest
                $ embedArith embedSemTest
                $ toSem @(Tensor t) embedSemTest
                $ toSem @(Debug t) embedSemTest unrecognizedOp

computeSemTest :: forall tInt tIndex tFloat tIntTensor t ts s . (
    t ~ MLIRTypes ts,
    MLIRInt tInt, MLIRFloat tFloat, MLIRIndex tIndex, IndexCast tInt tIndex,
    MLIRScf tInt, MLIRIntBool tIndex tInt, Lattice t,
    MLIRTensor tInt tIntTensor, MLIRTensorConstant tIntTensor,
    MLIRTensor tInt tIntTensor, MLIRTensorConstant tIntTensor,
    '[Poison, tInt, tIndex, tFloat, tIntTensor] :<: ts, Poisonable t, 
    Scoping s, ShowMLIR t, 
    HasFunctionTable [t] (Sem (FunctionEffects String t s) [t]) s,
    Printable t, HasOStream s, HasSem t s, HasBlockCalls [t] (Sem (BlockCallEffects String s) [t]) s)
    => MOperation -> s -> SemOutput s
computeSemTest mop s' = SemOutput (runMOpStateWriter @String @t (interpTensorSemTest @tInt @tIndex @tFloat @tIntTensor) embedSemTest mop s')

computeTensorSemTest :: MOperation -> TestState TensorTestValue -> SemOutput (TestState TensorTestValue)
computeTensorSemTest = computeSemTest @IntImpl @IndexImpl @FloatImpl @(TensorImpl IntImpl) @TensorTestValue

tensorSemanticsTests :: TestTree
tensorSemanticsTests = testGroup "tests for the semantics framework" [
    let externalPrintFn :: Operation
        externalPrintFn = parseOp [s|
            "func.func"() ({ }) {sym_name="printMemrefI64", function_type=(tensor<*xi64>) -> (), sym_visibility="private"} : () -> ()
            |]
        genericOutputMainFn :: Operation
        genericOutputMainFn = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %99 = "tensor.empty"() : () -> (tensor<3x1x3xi64>)
                "vector.print"() {stringLiteral="%99="} : () -> ()
                "vector.print"(%99) : (tensor<3x1x3xi64>) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut =
            computeTensorSemTest (Single externalPrintFn) initTestStateTensor >>=
            computeTensorSemTest (Single genericOutputMainFn)
    in testCase "empty tensors are poisons" $
        assertEqual "empty tensors are populated by poisons on all elements"
        "%99=[[[?,    ?,    ?]], \n [[?,    ?,    ?]], \n [[?,    ?,    ?]]]\n"
        (runMain $ getState semOut)
    ]