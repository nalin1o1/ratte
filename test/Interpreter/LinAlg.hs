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

module Interpreter.LinAlg where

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

type LinAlgValue = MLIRTypes '[IntImpl, IndexImpl, FloatImpl, TensorImpl IntImpl, Poison]

initTestStateLinAlg :: TestState LinAlgValue
initTestStateLinAlg = initTestState @LinAlgValue

interpLinAlgSemTest :: forall tInt tIndex tFloat tIntTensor ts s t (r :: EffectRow) a. (
    t ~ MLIRTypes ts,
    MLIRInt tInt, MLIRFloat tFloat, MLIRIndex tIndex, IndexCast tInt tIndex,
    MLIRScf tInt, MLIRIntBool tIndex tInt, Lattice t,
    MLIRTensor tInt tIntTensor, MLIRTensorConstant tIntTensor,
    '[Poison, tInt, tIndex, tFloat, tIntTensor] :<: ts, Poisonable t, 
    Scoping s, ShowMLIR t, 
    HasFunctionTable [t] (Sem (FunctionEffects String t s) [t]) s, 
    Printable t, HasOStream s, HasSem t s,
    Members '[FunctionTable [t], Assignment t, Scope, State s, Writer String, Fail] r) 
    => Sem (Vector t : Tensor t : LinAlg t : Scf t : Arith t : ArithBool t : ArithCast t : Debug t : DynFunc t : Func t : r) a -> Sem r a
interpLinAlgSemTest = 
      interpretFunc 
    . interpretDynFunc @tInt @tIntTensor
    . interpretDebug 
    . interpretArith @tInt @tIndex @tFloat
    . interpretScf @tInt 
    . interpretLinAlg @tInt @tIntTensor
    . interpretTensor @tInt @tIntTensor @tIndex
    . interpretVector

embedSemTest :: forall t (r :: EffectRow) . (
    Members '[Assignment t, BlockCall t] r)
    => Operation -> Sem (Vector t : Tensor t : LinAlg t : Scf t : Arith t : ArithBool t : ArithCast t : Debug t : DynFunc t : Func t : r) [t]
embedSemTest = toSem @(Func t) embedSemTest
                $ toSem @(DynFunc t) embedSemTest
                $ toSem @(Vector t) embedSemTest
                $ toSem @(Scf t) embedSemTest
                $ embedArith embedSemTest
                $ toSem @(LinAlg t) embedSemTest
                $ toSem @(Tensor t) embedSemTest
                $ toSem @(Debug t) embedSemTest unrecognizedOp

computeSemTest :: forall tInt tIndex tFloat tIntTensor t ts s . (
    t ~ MLIRTypes ts,
    MLIRInt tInt, MLIRFloat tFloat, MLIRIndex tIndex, IndexCast tInt tIndex,
    MLIRScf tInt, MLIRIntBool tIndex tInt, Lattice t,
    MLIRTensor tInt tIntTensor, MLIRTensorConstant tIntTensor,
    '[Poison, tInt, tIndex, tFloat, tIntTensor] :<: ts, Poisonable t, 
    Scoping s, ShowMLIR t, 
    HasFunctionTable [t] (Sem (FunctionEffects String t s) [t]) s,
    HasBlockCalls [t] (Sem (BlockCallEffects String s) [t]) s,
    Printable t, HasOStream s, HasSem t s)
    => MOperation -> s -> SemOutput s
computeSemTest mop s' = SemOutput (runMOpStateWriter @String @t (interpLinAlgSemTest @tInt @tIndex @tFloat @tIntTensor) embedSemTest mop s')

computeLinAlgSemTest :: MOperation -> TestState LinAlgValue -> SemOutput (TestState LinAlgValue)
computeLinAlgSemTest = computeSemTest @IntImpl @IndexImpl @FloatImpl @(TensorImpl IntImpl) @LinAlgValue

linAlgSemanticsTests :: TestTree
linAlgSemanticsTests = testGroup "tests for the semantics framework" [
    let externalPrintFn :: Operation
        externalPrintFn = parseOp [s|
            "func.func"() ({ }) {sym_name="printMemrefI64", function_type=(tensor<*xi64>) -> (), sym_visibility="private"} : () -> ()
            |]
        genericOutputMainFn :: Operation
        genericOutputMainFn = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %1 = "arith.constant"() {value=dense<[-1]> : tensor<1xi64>} : () -> (tensor<1xi64>)
                %10 = "arith.constant"() {value=dense<[[9]]> : tensor<1x1xi64>} : () -> (tensor<1x1xi64>)
                %22 = "arith.constant"() {value=dense<[[-23,-8,25],[20,16,4],[-2,-23,21]]> : tensor<3x3xi64>} : () -> (tensor<3x3xi64>)
                %68 = "arith.constant"() {value=dense<[[[12,-6,30]],[[-17,-9,6]],[[-17,-6,-10]]]> : tensor<3x1x3xi64>} : () -> (tensor<3x1x3xi64>)
                %336 = "linalg.generic"(%10, %1, %22, %68) <{
                        indexing_maps=[
                            // d0<1, d1<3, d2<1
                            affine_map<(d0, d1, d2) -> (d0, d2)>,      // [0, 0],    [0, 0],    [0, 0]
                            affine_map<(d0, d1, d2) -> (d2)>,          // [0],       [0],       [0]
                            affine_map<(d0, d1, d2) -> (d1, d1)>,      // [0, 0],    [1, 1],    [2, 2]
                            affine_map<(d0, d1, d2) -> (d1, d0, d1)>], // [0, 0, 0], [1, 0, 1], [2, 0, 2]
                        iterator_types = [#linalg.iterator_type<reduction>, #linalg.iterator_type<reduction>, #linalg.iterator_type<parallel>], 
                        operandSegmentSizes = array<i32: 3, 1>
                    }> ({
                    ^gbb0(%337 : i64, %338 : i64, %339 : i64, %340 : i64): 
                        %341 = "arith.ori"(%338, %337) : (i64, i64) -> (i64)
                        %342 = "arith.andi"(%341, %340) : (i64, i64) -> (i64)
                        "linalg.yield"(%337) : (i64) -> ()
                    }) : (tensor<1x1xi64>, tensor<1xi64>, tensor<3x3xi64>, tensor<3x1x3xi64>) -> (tensor<3x1x3xi64>)
                "vector.print"() {stringLiteral="%336="} : () -> ()
                "vector.print"(%336) : (tensor<3x1x3xi64>) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut =
            computeLinAlgSemTest (Single externalPrintFn) initTestStateLinAlg >>=
            computeLinAlgSemTest (Single genericOutputMainFn)
    in testCase "generic overwrites output buffer" $
        assertEqual "linalg.generic overwrites the output buffer with new results"
        "%336=[[[9,    ?,    ?]], \n [[?,    9,    ?]], \n [[?,    ?,    9]]]\n"
        (runMain $ getState semOut),

    let genericOutputMainFn :: Operation
        genericOutputMainFn = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %63 = "arith.constant"() {value=dense<[[[14]]]> : tensor<1x1x1xi64>} : () -> (tensor<1x1x1xi64>)
                %78 = "arith.constant"() {value=dense<[[[-7]],[[-4]],[[-8]]]> : tensor<3x1x1xi64>} : () -> (tensor<3x1x1xi64>)
                %26 = "arith.constant"() {value=dense<[[[-12]]]> : tensor<1x1x1xi64>} : () -> (tensor<1x1x1xi64>)
                %64 = "arith.constant"() {value=dense<[[[-27]]]> : tensor<1x1x1xi64>} : () -> (tensor<1x1x1xi64>)
                %2 = "arith.constant"() {value=dense<[25]> : tensor<1xi64>} : () -> (tensor<1xi64>)
                %18 = "arith.constant"() {value=dense<[[-9],[28],[12]]> : tensor<3x1xi64>} : () -> (tensor<3x1xi64>)
                %328, %329 = "linalg.generic"(%63, %78, %26, %64, %2, %18) <{
                    indexing_maps=[ // d0<1, d1<1, d2<1, d3<3, d4<1
                        affine_map<(d0, d1, d2, d3, d4) -> (d0, d2, d0)>, // 
                        affine_map<(d0, d1, d2, d3, d4) -> (d3, d2, d2)>, // 
                        affine_map<(d0, d1, d2, d3, d4) -> (d4, d1, d0)>, // 
                        affine_map<(d0, d1, d2, d3, d4) -> (d2, d2, d4)>, // 
                        affine_map<(d0, d1, d2, d3, d4) -> (d4)>,         // [0],    [0],    [0]
                        affine_map<(d0, d1, d2, d3, d4) -> (d3, d4)>],    // [0, 0], [1, 0], [2, 0]
                    iterator_types=[
                        #linalg.iterator_type<reduction>, 
                        #linalg.iterator_type<reduction>, 
                        #linalg.iterator_type<parallel>, 
                        #linalg.iterator_type<reduction>, 
                        #linalg.iterator_type<reduction>],
                    operandSegmentSizes = array<i32: 4, 2>
                }> ({
                ^gbb0(%330 : i64, %331 : i64, %332 : i64, %333 : i64, %334 : i64, %335 : i64): 
                    // %330=14, %331=-7, %332=-12, %333=-27, %334=25, %335=-9 -> %334=-300, %335=25
                    // %330=14, %331=-4, %332=-12, %333=-27, %334=300, %335=25 -> %334=3600, %335=-300
                    // %330=14, %331=-8, %332=-12, %333=-27, %334=25, %335=12 -> %334=-43200, %335=3600
                    %336 = "arith.muli"(%332, %334) : (i64, i64) -> (i64)
                    "linalg.yield"(%336, %334) : (i64, i64) -> ()
                }) : (tensor<1x1x1xi64>, tensor<3x1x1xi64>, tensor<1x1x1xi64>, tensor<1x1x1xi64>, tensor<1xi64>, tensor<3x1xi64>) -> (tensor<1xi64>, tensor<3x1xi64>)
                "vector.print"() {stringLiteral="%328="} : () -> ()
                "vector.print"(%328) : (tensor<1xi64>) -> ()
                "vector.print"() {stringLiteral="%329="} : () -> ()
                "vector.print"(%329) : (tensor<3x1xi64>) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeLinAlgSemTest (Single genericOutputMainFn) initTestStateLinAlg
    in testCase "linalg.generic reduction semantics test" $
        assertEqual "linalg.generic semantics for reductions: should update old values"
        "%328=[-43200]\n%329=[[25], \n [-300], \n [3600]]\n"
        (runMain $ getState semOut),

    -- reduction/parallel index: ordering not guaranteed. But in conservative lowerings the ordering is fixed for both
    -- so marking the indices parallel or reduction doesn't matter.
    -- when well defined: the update operation is commutative so can be done in any order
    -- what do we mean by commutative: the operation can be seen as a mapping:
    -- [u -> v] -> [index on u] -> [output on v]
    -- where each indexing gets the mapping applied and writes to the corresponding location in the output.
    -- so to capture all of the effects of the mapping, we have
    -- f_[in, out] = Write [out] (Read [in, out] tensor) ()
    -- and for all of the indices in the indexing space, the updates should end up with the same result
    -- commutative: the functions f_[in, out] should be commutative for all valid index=[in, out] combinations

    -- step 1: make sure semantics work for naive orderings
    -- step 2: try to see if the results would actually be well-defined here?
    -- step 3: when is the result even well-defined? can we generate only well-defined results?
    let genericOutputMainFn :: Operation
        genericOutputMainFn = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %3 = "arith.constant"() {value=dense<[14]> : tensor<1xi64>} : () -> (tensor<1xi64>)
                %2 = "arith.constant"() {value=dense<[15]> : tensor<1xi64>} : () -> (tensor<1xi64>)
                %44 = "arith.constant"() {value=dense<[[[-6],[-3],[10]]]> : tensor<1x3x1xi64>} : () -> (tensor<1x3x1xi64>)
                %328, %329 = "linalg.generic"(%3, %2, %44) <{
                    indexing_maps=[
                        affine_map<(d0, d1) -> (d1)>, 
                        affine_map<(d0, d1) -> (d1)>, 
                        affine_map<(d0, d1) -> (d1, d0, d1)>],
                    iterator_types=[#linalg.iterator_type<parallel>, #linalg.iterator_type<parallel>],
                    operandSegmentSizes = array<i32: 1, 2>
                }> ({
                ^gbb0(%330 : i64, %331 : i64, %332 : i64): 
                    // %330=%3[0]=14, %331=%328[0]=15, %332=%329[0,0,0]=-6 -> %333=-6; %331=15 -> %328[0]=-6; %329[0,0,0]=15
                    // %330=%3[0]=14, %331=%328[0]=-6, %332=%329[0,1,0]=-3 -> %333=-3; %331=-6 -> %328[0]=-3; %329[0,1,0]=-6
                    // %330=%3[0]=14, %331=%328[0]=-3, %332=%329[0,2,0]=10 -> %333=10; %331=-3 -> %328[0]=10; %329[0,2,0]=-3
                    %333 = "arith.minsi"(%332, %332) : (i64, i64) -> (i64)
                    "linalg.yield"(%333, %331) : (i64, i64) -> ()
                }) : (tensor<1xi64>, tensor<1xi64>, tensor<1x3x1xi64>) -> (tensor<1xi64>, tensor<1x3x1xi64>)
                "vector.print"() {stringLiteral="%328="} : () -> ()
                "vector.print"(%328) : (tensor<1xi64>) -> ()
                "vector.print"() {stringLiteral="%329="} : () -> ()
                "vector.print"(%329) : (tensor<1x3x1xi64>) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeLinAlgSemTest (Single genericOutputMainFn) initTestStateLinAlg
    in testCase "linalg.generic parallel semantics test 2" $
        assertEqual "linalg.generic semantics for parallel loops, yields should assign to the correct values"
        "%328=[10]\n%329=[[[15], \n  [-6], \n  [-3]]]\n"
        (runMain $ getState semOut),

    let genericOutputMainFn :: Operation
        genericOutputMainFn = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %1 = "arith.constant"() {value=dense<[[[10, 20]]]> : tensor<1x1x2xi64>} : () -> tensor<1x1x2xi64>
                %2 = "arith.constant"() {value=dense<-1> : tensor<1xi64>} : () -> tensor<1xi64>
                %3 = "arith.constant"() {value=dense<
                        [[[0], 
                          [-2]], 
                         [[-1], 
                          [0]]]> : tensor<2x2x1xi64>} : () -> tensor<2x2x1xi64>
                %4 = "linalg.generic"(%1, %2, %3) <{
                    indexing_maps=[
                        affine_map<(d0, d1) -> (d1, d1, d0)>, // accesses %1[0,0,0], %1[0,0,1]
                        affine_map<(d0, d1) -> (d1)>,         // accesses %2[0],     %2[0]
                        affine_map<(d0, d1) -> (d0, d0, d1)>  // accesses %3[0,0,0], %3[1,1,0] 
                        ],
                    iterator_types=[#linalg.iterator_type<reduction>, #linalg.iterator_type<reduction>],
                    operandSegmentSizes = array<i32: 2, 1>
                    }> ({
                    ^gbb0(%10 : i64, %11 : i64, %12 : i64): 
                        "linalg.yield"(%10) : (i64) -> ()
                    }) : (tensor<1x1x2xi64>, tensor<1xi64>, tensor<2x2x1xi64>) -> (tensor<2x2x1xi64>)
                "vector.print"() {stringLiteral="%4="} : () -> ()
                "vector.print"(%4) : (tensor<2x2x1xi64>) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeLinAlgSemTest (Single genericOutputMainFn) initTestStateLinAlg
    in testCase "linalg.generic incomplete indexing" $
        assertEqual "linalg.generic locations not indexed completely should be undef"
        "%4=[[[10], \n  [?]], \n [[?], \n  [20]]]\n"
        (runMain $ getState semOut),

    let genericOutputMainFn :: Operation
        genericOutputMainFn = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %4 = "arith.constant"() {value=dense<[-27,-15]> : tensor<2xi64>} : () -> (tensor<2xi64>)
                %7 = "arith.constant"() {value=dense<[[15]]> : tensor<1x1xi64>} : () -> (tensor<1x1xi64>)
                %22 = "arith.constant"() {value=dense<[[-9],[-15]]> : tensor<2x1xi64>} : () -> (tensor<2x1xi64>)
                %24 = "arith.constant"() {value=dense<[[28,16],[-27,18]]> : tensor<2x2xi64>} : () -> (tensor<2x2xi64>)
                %328 = "linalg.generic"(%4, %24) <{
                    indexing_maps=[affine_map<(d0) -> (d0)>, affine_map<(d0) -> (d0, d0)>],
                    iterator_types=[#linalg.iterator_type<reduction>],
                    operandSegmentSizes = array<i32: 1, 1>
                }> ({
                ^gbb0(%329 : i64, %330 : i64): 
                    %331 = "arith.minui"(%329, %330) : (i64, i64) -> (i64)
                    %332 = "arith.maxui"(%331, %330) : (i64, i64) -> (i64)
                    %333 = "arith.subi"(%332, %331) : (i64, i64) -> (i64)
                    "linalg.yield"(%330) : (i64) -> ()
                }) : (tensor<2xi64>, tensor<2x2xi64>) -> (tensor<2x2xi64>)
                %334 = "linalg.generic"(%7, %22) <{
                    indexing_maps=[affine_map<(d0, d1) -> (d1, d1)>, affine_map<(d0, d1) -> (d0, d1)>],
                    iterator_types=[#linalg.iterator_type<parallel>, #linalg.iterator_type<reduction>],
                    operandSegmentSizes = array<i32: 1, 1>
                }> ({
                ^gbb0(%335 : i64, %336 : i64): 
                    %337 = "arith.andi"(%336, %335) : (i64, i64) -> (i64)
                    "linalg.yield"(%335) : (i64) -> ()
                }) : (tensor<1x1xi64>, tensor<2x1xi64>) -> (tensor<2x1xi64>)
                %338 = "arith.constant"() {value=0 : index} : () -> (index)
                %339 = "arith.constant"() {value=0 : index} : () -> (index)
                %340 = "tensor.extract"(%328, %338, %339) : (tensor<2x2xi64>, index, index) -> (i64)
                "vector.print"() {stringLiteral="%328[0,0]="} : () -> ()
                "vector.print"(%340) : (i64) -> ()
                %341 = "arith.constant"() {value=1 : index} : () -> (index)
                %342 = "arith.constant"() {value=1 : index} : () -> (index)
                %343 = "tensor.extract"(%328, %341, %342) : (tensor<2x2xi64>, index, index) -> (i64)
                "vector.print"() {stringLiteral="%328[1,1]="} : () -> ()
                "vector.print"(%343) : (i64) -> ()
                %344 = "tensor.extract"(%334, %339, %339) : (tensor<2x1xi64>, index, index) -> (i64)
                "vector.print"() {stringLiteral="%334[0,0]="} : () -> ()
                "vector.print"(%344) : (i64) -> ()
                %345 = "tensor.extract"(%334, %342, %338) : (tensor<2x1xi64>, index, index) -> (i64)
                "vector.print"() {stringLiteral="%334[1,0]="} : () -> ()
                "vector.print"(%345) : (i64) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = computeLinAlgSemTest (Single genericOutputMainFn) initTestStateLinAlg
    in testCase "printing after indexing should not have extra spaces" $
        assertEqual "output should not have spaces"
        "%328[0,0]=28\n%328[1,1]=18\n%334[0,0]=15\n%334[1,0]=15\n"
        (runMain $ getState semOut),

    let externalPrintFn :: Operation
        externalPrintFn = parseOp [s|
                "func.func"() ({}) {sym_name="printMemrefI64", function_type=(tensor<*xi64>) -> (), sym_visibility="private"} : () -> ()
            |]
        mainFn :: Operation
        mainFn = parseOp [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %1 = "arith.constant"() {value=dense<[-1]> : tensor<1xi64>} : () -> (tensor<1xi64>)
                %10 = "arith.constant"() {value=dense<[[9]]> : tensor<1x1xi64>} : () -> (tensor<1x1xi64>)
                %22 = "arith.constant"() {value=dense<[[-23,-8,25],[20,16,4],[-2,-23,21]]> : tensor<3x3xi64>} : () -> (tensor<3x3xi64>)
                %68 = "arith.constant"() {value=dense<[[[12,-6,30]],[[-17,-9,6]],[[-17,-6,-10]]]> : tensor<3x1x3xi64>} : () -> (tensor<3x1x3xi64>)
                %336 = "linalg.generic"(%10, %1, %22, %68) <{
                        indexing_maps=[
                            affine_map<(d0, d1, d2) -> (d0, d2)>, 
                            affine_map<(d0, d1, d2) -> (d2)>, 
                            affine_map<(d0, d1, d2) -> (d1, d1)>, 
                            affine_map<(d0, d1, d2) -> (d1, d0, d1)>],
                        iterator_types = [#linalg.iterator_type<reduction>, #linalg.iterator_type<reduction>, #linalg.iterator_type<parallel>], 
                        operandSegmentSizes = array<i32: 3, 1>
                    }> ({
                    ^gbb0(%337 : i64, %338 : i64, %339 : i64, %340 : i64): 
                        %341 = "arith.ori"(%338, %337) : (i64, i64) -> (i64)
                        %342 = "arith.andi"(%341, %340) : (i64, i64) -> (i64)
                        "linalg.yield"(%337) : (i64) -> ()
                    }) : (tensor<1x1xi64>, tensor<1xi64>, tensor<3x3xi64>, tensor<3x1x3xi64>) -> (tensor<3x1x3xi64>)
                "vector.print"() {stringLiteral="%336="} : () -> ()
                "vector.print"( %336) : (tensor<3x1x3xi64>) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
        semOut = 
            computeLinAlgSemTest (Single externalPrintFn) initTestStateLinAlg >>=
            computeLinAlgSemTest (Single mainFn)
    in testCase "generic operation on ori and andi" $
        assertEqual "generic {ori; andi} should compute a matrix" 
        "%336=[[[9,    ?,    ?]], \n [[?,    9,    ?]], \n [[?,    ?,    9]]]\n"
        (runMain $ getState semOut)
    ]

linAlgInterpreterTests :: TestTree
linAlgInterpreterTests = testGroup "tests for the interpreter internals of linalg ops" [
    let arrShapes :: [ArrayShape]
        arrShapes = [[1,1,2],[1],[2,2,1]] -- 1x1x2, 1, 2x2x1
        affineMaps :: [AffineMap]
        affineMaps = [
            MkAffineMap [MkAffineVar 0, MkAffineVar 1] [MkAffineVar 1, MkAffineVar 1, MkAffineVar 0], -- (d0, d0) -> (d0, d0, d0): d0<2, d0<1 
            MkAffineMap [MkAffineVar 0, MkAffineVar 1] [MkAffineVar 1],                               -- (d0, d0) -> (d0)
            MkAffineMap [MkAffineVar 0, MkAffineVar 1] [MkAffineVar 0, MkAffineVar 0, MkAffineVar 1]] -- (d0, d0) -> (d0, d0, d0)
    in testCase "loop indices are computed correctly: normal case (2 args)" $
        assertEqual "getLoopIndices arrShapes affineMaps produces valid list of indices"
        [[[0,0,0], [0], [0,0,0]], [[0,0,1], [0], [1,1,0]]]
        (getLoopIndices arrShapes affineMaps)
    ]