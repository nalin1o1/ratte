{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE DataKinds #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE PolyKinds #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE TypeFamilies #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE QuasiQuotes #-}
{-# OPTIONS_GHC -Wall #-}

module Parser where

import Test.Tasty

import GenLib
import Test.Tasty.HUnit
import Data.String.QQ

parserTests :: TestTree
parserTests = testGroup "tests for the parser" [
    let expected = MkOp [MkVal I1 (MkId 128)] "arith.andi" [MkVal I1 (MkId 126), MkVal I1 (MkId 127)] [] [] [] ([I1, I1]-->[I1]) 
        inputStr = [s|%128 = "arith.andi"(%126, %127) : (i1, i1) -> (i1)|]
    in testCase "parse single operation line" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [MkVal I1 (MkId 128)] "arith.andi" [MkVal I1 (MkId 126), MkVal I1 (MkId 127)] [] [] [] ([I1, I1]-->[I1]) 
        inputStr = [s|  %128 = "arith.andi"  (%126, %127) : (i1, i1) -> (i1)   |]
    in testCase "parse op with whitespaces in between" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [MkVal I1 (MkId 128)] "arith.andi" [MkVal I1 (MkId 126), MkVal I1 (MkId 127)] [] [] [] ([I1, I1]-->[I1]) 
        inputStr = [s|  %128 = "arith.andi" 
             (%126, %127) :
              (i1, i1) -> (i1)   |]
    in testCase "parse op with newlines" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [] "scf.yield" [MkVal I1 (MkId 123)] [] [] [] ([I1]-->[]) 
        inputStr = [s|"scf.yield"(%123) : (i1) -> ()|]
    in testCase "parse op without return results" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [MkVal I1 (MkId 125)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I1 (-1)] ([]-->[I1]) 
        inputStr = [s|%125 = "arith.constant"() {value=-1 : i1} : () -> (i1)|]
    in testCase "constant operation parsing (with integer attr)" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [MkVal I1 (MkId 126)] "arith.cmpi" [MkVal I1 (MkId 27), MkVal I1 (MkId 124)] [] [] ["predicate" :^ IntegerAttr I64 0] ([I1, I1]-->[I1]) 
        inputStr = [s|%126 = "arith.cmpi"(%27, %124) {predicate=0 : i64} : (i1, i1) -> (i1)|]
    in testCase "cmpi operation parsing (with integer attr)" $ parseMlirOp inputStr @?= Right expected,

    -- function types
    let expected = MkOp [] "func.func" [] [] [] ["function_type" :^ TypeAttr (MkFuncType [] [I1]), "sym_name" :^ StringAttr "main"] ([]-->[]) 
        inputStr = [s|"func.func"() <{function_type = () -> i1, sym_name = "main"}>  : () -> ()|]
    in testCase "function type and dictionary props parsing (() -> i1)" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [] "func.func" [] [] [] ["function_type" :^ TypeAttr (MkFuncType [] [I1]), "sym_name" :^ StringAttr "main"] ([]-->[]) 
        inputStr = [s|"func.func"() <{function_type = () -> (i1), sym_name = "main"}>  : () -> ()|]
    in testCase "function type and dictionary props parsing (() -> (i1))" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [] "func.func" [] [] [] ["function_type" :^ TypeAttr (MkFuncType [I1] [I1]), "sym_name" :^ StringAttr "main"] ([I1]-->[]) 
        inputStr = [s|"func.func"() <{function_type = (i1) -> (i1), sym_name = "main"}>  : i1 -> ()|]
    in testCase "function type and dictionary props parsing (I1 -> ())" $ parseMlirOp inputStr @?= Right expected,

    -- nested function types (not currently supported)

    -- attributes
    let expected = MkOp [MkVal I1 (MkId 0)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I1 0] ([]-->[I1]) 
        inputStr = [s|%0 = "arith.constant"() <{value = false}> : () -> i1|]
    in testCase "boolean literal in constant operation" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [] "vector.print" [] [] [] ["stringLiteral" :^ StringAttr "%750="] ([]-->[]) 
        inputStr = [s|"vector.print"() {stringLiteral="%750="} : () -> ()|]
    in testCase "vector printing string literal" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [] "vector.print" [MkVal I1 (MkId 3)] [] [] [] ([I1]-->[]) 
        inputStr = [s|"vector.print"(%3) <{punctuation = #vector.punctuation<newline>}> : (i1) -> ()|]
    in testCase "ignored attribute: punctuation" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [] "vector.print" [MkVal I1 (MkId 3)] [] [] ["stringLiteral" :^ StringAttr "%750="] ([I1]-->[]) 
        inputStr = [s|"vector.print"(%3) <{punctuation = #vector.punctuation<newline>, stringLiteral="%750="}> : (i1) -> ()|]
    in testCase "ignored attribute mixed with normal attribute" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [MkVal I1 (MkId 2)] "arith.subi" [MkVal I1 (MkId 0), MkVal I1 (MkId 1)] [] [] [] ([I1, I1]-->[I1]) 
        inputStr = [s|%2 = "arith.subi"(%0, %1) <{overflowFlags = #arith.overflow<none>}> : (i1, i1) -> i1|]
    in testCase "ignored attribute: overflowFlags" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkRegion [MkBlock "bb0" [] [
            MkOp [MkVal I1 (MkId 123)] "arith.divsi" [MkVal I1 (MkId 54), MkVal I1 (MkId 120)] [] [] [] ([I1, I1]-->[I1]),
            MkOp [] "scf.yield" [MkVal I1 (MkId 123)] [] [] [] ([I1]-->[])
            ]]
        inputStr = [s|{
            ^bb0(): 
                %123 = "arith.divsi"(%54, %120) : (i1, i1) -> (i1)
                "scf.yield"(%123) : (i1) -> ()
            }|]
    in testCase "block with operations" $ parseMlirRegion inputStr @?= Right expected,

    let expected = MkBlock "entry" [MkTv (MkVal I1 (MkId 1)), MkTv (MkVal I64 (MkId 5))] [
                        MkOp [MkVal I1 (MkId 0)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I1 1] ([]-->[I1]),
                        MkOp [] "func.return" [] [] [] [] ([]-->[])
                    ]
        inputStr = [s|
                ^entry(%1 : i1, %5 :  i64):
                    %0 = "arith.constant"() <{value = true}> : () -> i1
                    "func.return"() : () -> ()
            |]
    in testCase "block with arguments" $ parseMlirBlock inputStr @?= Right expected,

    let expected = MkBlock "hehe" [] [
                        MkOp [] "func.return" [] [] [] [] ([]-->[])
                    ]
        inputStr = [s|
                ^hehe:
                    "func.return"() : () -> ()
            |]
    in testCase "block with no arguments" $ parseMlirBlock inputStr @?= Right expected,

    let expected = MkRegion [
                    MkBlock "entry" [] [
                        MkOp [MkVal I1 (MkId 0)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I1 1] ([]-->[I1]),
                        MkOp [] "vector.print" [MkVal I1 (MkId 0)] [] [] [] ([I1]-->[]),
                        MkOp [MkVal I16 (MkId 1)] "arith.extsi" [MkVal I1 (MkId 0)] [] [] [] ([I1]-->[I16]),
                        MkOp [] "vector.print" [MkVal I16 (MkId 1)] [] [] [] ([I16]-->[]),
                        MkOp [] "func.return" [] [] [] [] ([]-->[])
                    ]]
        inputStr = [s|
            {
                ^entry:
                    %0 = "arith.constant"() <{value = true}> : () -> i1
                    "vector.print"(%0) <{punctuation = #vector.punctuation<newline>}> : (i1) -> ()
                    %1 = "arith.extsi"(%0) : (i1) -> i16
                    "vector.print"(%1) <{punctuation = #vector.punctuation<newline>}> : (i16) -> ()
                    "func.return"() : () -> ()
            } |]
    in testCase "single function region" $ parseMlirRegion inputStr @?= Right expected,

    let expected = 
            MkOp [] "func.func" [] [] [rgn] ["function_type" :^ TypeAttr (MkFuncType [] []), "sym_name" :^ StringAttr "main"] ([]-->[])
            where
                rgn = MkRegion [
                    MkBlock "entry" [] [
                        MkOp [MkVal I1 (MkId 0)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I1 1] ([]-->[I1]),
                        MkOp [] "vector.print" [MkVal I1 (MkId 0)] [] [] [] ([I1]-->[]),
                        MkOp [MkVal I16 (MkId 1)] "arith.extsi" [MkVal I1 (MkId 0)] [] [] [] ([I1]-->[I16]),
                        MkOp [] "vector.print" [MkVal I16 (MkId 1)] [] [] [] ([I16]-->[]),
                        MkOp [] "func.return" [] [] [] [] ([]-->[])
                    ]]
        inputStr = [s|
            "func.func"() <{function_type = () -> (), sym_name = "main"}> ({
                ^entry:
                    %0 = "arith.constant"() <{value = true}> : () -> i1
                    "vector.print"(%0) <{punctuation = #vector.punctuation<newline>}> : (i1) -> ()
                    %1 = "arith.extsi"(%0) : (i1) -> i16
                    "vector.print"(%1) <{punctuation = #vector.punctuation<newline>}> : (i16) -> ()
                    "func.return"() : () -> ()
            }) : () -> ()       |]
    in testCase "function with region" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [] "builtin.module" [] [] [rgn] [] ([]-->[])
        rgn = MkRegion [
            MkBlock "entry" [] [
                MkOp [] "func.func" [] [] [mainRgn] ["function_type" :^ TypeAttr (MkFuncType [I1] [I1]), "sym_name" :^ StringAttr "main"] ([]-->[]),
                MkOp [] "func.func" [] [] [f0Rgn] ["function_type" :^ TypeAttr (MkFuncType [] [I1]), "sym_name" :^ StringAttr "f0"] ([]-->[])
            ]]
        mainRgn = MkRegion [
            MkBlock "entry" [] [
                MkOp [MkVal I1 (MkId 0)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I1 0] ([]-->[I1]),
                MkOp [MkVal I1 (MkId 1)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I1 1] ([]-->[I1]),
                MkOp [MkVal I1 (MkId 2)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I1 1] ([]-->[I1]),
                MkOp [MkVal I1 (MkId 3)] "arith.cmpi" [MkVal I1 (MkId 0), MkVal I1 (MkId 1)] [] [] ["predicate" :^ IntegerAttr I64 2] ([I1, I1]-->[I1]),
                MkOp [MkVal I1 (MkId 4)] "arith.cmpi" [MkVal I1 (MkId 0), MkVal I1 (MkId 2)] [] [] ["predicate" :^ IntegerAttr I64 2] ([I1, I1]-->[I1]),
                MkOp [] "vector.print" [MkVal I1 (MkId 3)] [] [] [] ([I1]-->[]),
                MkOp [] "vector.print" [MkVal I1 (MkId 4)] [] [] [] ([I1]-->[]),
                MkOp [] "func.return" [] [] [] [] ([]-->[])
            ]]
        f0Rgn = MkRegion [
            MkBlock "entry" [] [
                MkOp [MkVal I1 (MkId 0)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I1 1] ([]-->[I1]),
                MkOp [MkVal I1 (MkId 1)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I1 1] ([]-->[I1]),
                MkOp [MkVal I1 (MkId 2)] "arith.subi" [MkVal I1 (MkId 0), MkVal I1 (MkId 1)] [] [] [] ([I1, I1]-->[I1]),
                MkOp [] "func.return" [MkVal I1 (MkId 2)] [] [] [] ([I1]-->[])
            ]]
        inputStr = [s|
            "builtin.module"() ({
                "func.func"() <{function_type = (i1) -> (i1), sym_name = "main"}> ({
                    %0 = "arith.constant"() <{value = false}> : () -> i1
                    %1 = "arith.constant"() <{value = true}> : () -> i1
                    %2 = "arith.constant"() <{value = true}> : () -> i1
                    %3 = "arith.cmpi"(%0, %1) <{predicate = 2 : i64}> : (i1, i1) -> i1
                    %4 = "arith.cmpi"(%0, %2) <{predicate = 2 : i64}> : (i1, i1) -> i1
                    "vector.print"(%3) <{punctuation = #vector.punctuation<newline>}> : (i1) -> ()
                    "vector.print"(%4) <{punctuation = #vector.punctuation<newline>}> : (i1) -> ()
                    "func.return"() : () -> ()
                }) : () -> ()
                "func.func"() <{function_type = () -> i1, sym_name = "f0"}> ({
                    %0 = "arith.constant"() <{value = true}> : () -> i1
                    %1 = "arith.constant"() <{value = true}> : () -> i1
                    %2 = "arith.subi"(%0, %1) <{overflowFlags = #arith.overflow<none>}> : (i1, i1) -> i1
                    "func.return"(%2) : (i1) -> ()
                }) : () -> ()
            }) : () -> () |]
    in testCase "module with multiple functions and regions" $ parseMlirOp inputStr @?= Right expected,

    let expected = 
            MkOp [] "func.func" [] [] [rgn] ["sym_name" :^ StringAttr "main", "function_type" :^ TypeAttr (MkFuncType [] [])] ([]-->[])
            where
                rgn = MkRegion [
                    MkBlock "entry" [] [
                        MkOp [MkVal I64 (MkId 0)] "arith.constant" [] [] [] ["value" :^ IntegerAttr I64 5] ([]-->[I64]),
                        MkOp [MkVal I64 (MkId 1)] "func.call" [MkVal I64 (MkId 0)] [] [] ["callee" :^ FlatSymbolRefAttr "mul2"] ([I64]-->[I64]),
                        MkOp [] "debug.error_env" [] [] [] [] ([]-->[]),
                        MkOp [] "vector.print" [MkVal I64 (MkId 1)] [] [] [] ([I64]-->[]),
                        MkOp [] "func.return" [] [] [] [] ([]-->[])
                    ]]
        inputStr = [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() {value = 5 : i64} : () -> i64
                %1 = "func.call"(%0) {callee = @mul2} : (i64) -> i64
                "debug.error_env"() : () -> ()
                "vector.print"(%1) : (i64) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
    in testCase "function with region and function calls" $ parseMlirOp inputStr @?= Right expected,

    let t112 = MkTensorType (C [I 1, I 1, I 2]) I64
        t1 = MkTensorType (C [I 1]) I64
        t221 = MkTensorType (C [I 2, I 2, I 1]) I64
        map1 = MkAffineMap [MkAffineVar 0, MkAffineVar 1] [MkAffineVar 1, MkAffineVar 1, MkAffineVar 0]
        map2 = MkAffineMap [MkAffineVar 0, MkAffineVar 1] [MkAffineVar 1]
        map3 = MkAffineMap [MkAffineVar 0, MkAffineVar 1] [MkAffineVar 0, MkAffineVar 0, MkAffineVar 1]
        expected = 
            MkOp [MkVal t221 (MkId 3)] "linalg.generic" [MkVal t112 (MkId 0), MkVal t1 (MkId 1), MkVal t221 (MkId 2)] [] [rgn] 
                [
                    "indexing_maps" :^ ArrayAttr [AffineMapAttr map1, AffineMapAttr map2, AffineMapAttr map3]
                  , "iterator_types" :^ ArrayAttr [StringAttr "reduction", StringAttr "reduction"]
                  , "operandSegmentSizes" :^ arrayI 32 [2, 1]
                ] 
                ([t112, t1, t221]-->[t221])
            where
                rgn = MkRegion [
                    MkBlock "bb0" [MkTv (MkVal I64 (MkId 5)), MkTv (MkVal I64 (MkId 6)), MkTv (MkVal I64 (MkId 7))] [
                        MkOp [] "linalg.yield" [MkVal I64 (MkId 5)] [] [] [] ([I64]-->[])
                    ]]
        inputStr = [s|
            %3 = "linalg.generic"(%0, %1, %2) <{
                indexing_maps = [
                    affine_map<(d0, d1) -> (d1, d1, d0)>, 
                    affine_map<(d0, d1) -> (d1)>, 
                    affine_map<(d0, d1) -> (d0, d0, d1)>], 
                iterator_types = [#linalg.iterator_type<reduction>, #linalg.iterator_type<reduction>], 
                operandSegmentSizes = array<i32: 2, 1>}> ({
                    ^bb0(%5: i64, %6: i64, %7: i64):
                    "linalg.yield"(%5) : (i64) -> ()
                }) : (tensor<1x1x2xi64>, tensor<1xi64>, tensor<2x2x1xi64>) -> tensor<2x2x1xi64>
            |]
    in testCase "linalg generic operation" $ parseMlirOp inputStr @?= Right expected,

    let t1 = MkTensorType (C [I 1]) I64
        t221 = MkTensorType (C [I 2, I 2, I 1]) I64
        t112 = MkTensorType (C [I 1, I 1, I 2]) I64
        expected = 
            MkOp [] "func.func" [] [] [rgn] ["sym_name" :^ StringAttr "main", "function_type" :^ TypeAttr (MkFuncType [] [])] ([]-->[])
            where
                rgn = MkRegion [
                    MkBlock "entry" [] [
                        MkOp [MkVal t112 (MkId 0)] "arith.constant" [] [] [] 
                            ["value" :^ DenseAttr t112 (Int3D [[[10, 20]]])]
                            ([]-->[t112]),
                        MkOp [MkVal t1 (MkId 1)] "arith.constant" [] [] [] 
                            ["value" :^ DenseAttr t1 (Int1D [-1])]
                            ([]-->[t1]),
                        MkOp [MkVal t221 (MkId 2)] "arith.constant" [] [] [] 
                            ["value" :^ DenseAttr t221 (Int3D [[[0], [-2]], [[-1], [0]]])]
                            ([]-->[t221]),
                        MkOp [] "func.return" [] [] [] [] ([]-->[])
                    ]]
        inputStr = [s|
            "func.func"() <{sym_name = "main", function_type = () -> ()}> ({
                %0 = "arith.constant"() <{value = dense<[[[10, 20]]]> : tensor<1x1x2xi64>}> : () -> tensor<1x1x2xi64>
                %1 = "arith.constant"() <{value = dense<-1> : tensor<1xi64>}> : () -> tensor<1xi64>
                %2 = "arith.constant"() <{value = dense<[[[0], [-2]], [[-1], [0]]]> : tensor<2x2x1xi64>}> : () -> tensor<2x2x1xi64>
                "func.return"() : () -> ()
            }) : () -> ()
            |]
    in testCase "tensor constants" $ parseMlirOp inputStr @?= Right expected,

    let t3i = MkTensorType (C [I 3]) Index
        expected = 
            MkOp [] "func.func" [] [] [rgn] ["function_type" :^ TypeAttr (MkFuncType [] []), "sym_name" :^ StringAttr "main"] ([]-->[])
            where
                rgn = MkRegion [
                    MkBlock "entry" [] [
                        MkOp [MkVal t3i (MkId 0)] "arith.constant" [] [] [] 
                            ["value" :^ DenseAttr t3i (Int1D [5, 4, 3])]
                            ([]-->[t3i]),
                        MkOp [MkVal I1 (MkId 1)] "arith.constant" [] [] [] 
                            ["value" :^ IntegerAttr I1 1]
                            ([]-->[I1]),
                        MkOp [MkVal t3i (MkId 2)] "arith.select" [MkVal I1 (MkId 1), MkVal t3i (MkId 0), MkVal t3i (MkId 0)] [] [] 
                            [] 
                            ([I1, t3i, t3i]-->[t3i]),
                        MkOp [MkVal Index (MkId 3)] "arith.constant" [] [] [] 
                            ["value" :^ IntegerAttr Index 1]
                            ([]-->[Index]),
                        MkOp [] "cf.br" [MkVal Index (MkId 3)] [MkSuccessor "bb1"] [] [] ([Index]-->[])
                    ],
                    MkBlock "bb1" [MkTv (MkVal Index (MkId 4))] [
                        MkOp [MkVal Index (MkId 5)] "tensor.extract" [MkVal t3i (MkId 2), MkVal Index (MkId 4)] [] [] 
                            []
                            ([t3i, Index]-->[Index]),
                        MkOp [] "vector.print" [MkVal Index (MkId 5)] [] [] [] ([Index]-->[]),
                        MkOp [] "func.return" [] [] [] [] ([]-->[])
                    ]]
        inputStr = [s|
            "func.func"() <{function_type = () -> (), sym_name = "main"}> ({
                %0 = "arith.constant"() <{value = dense<[5, 4, 3]> : tensor<3xindex>}> : () -> tensor<3xindex>
                %1 = "arith.constant"() <{value = true}> : () -> i1
                %2 = "arith.select"(%1, %0, %0) : (i1, tensor<3xindex>, tensor<3xindex>) -> tensor<3xindex>
                %3 = "arith.constant"() <{value = 1 : index}> : () -> index
                "cf.br"(%3)[^bb1] : (index) -> ()
              ^bb1(%4: index):  // pred: ^bb0
                %5 = "tensor.extract"(%2, %4) : (tensor<3xindex>, index) -> index
                "vector.print"(%5) <{punctuation = #vector.punctuation<newline>}> : (index) -> ()
                "func.return"() : () -> ()
            }) : () -> ()
            |]
    in testCase "function with successors" $ parseMlirOp inputStr @?= Right expected,

    let expected = 
            MkOp [] "func.func" [] [] [MkRegion []] 
                ["sym_name" :^ StringAttr "printMemrefI64", 
                 "function_type" :^ TypeAttr (MkFuncType [MkTensorType D I64] []),
                 "sym_visibility" :^ StringAttr "private"]
                ([]-->[])
        inputStr = [s|
            "func.func"() ({}) {sym_name="printMemrefI64", function_type=(tensor<*xi64>) -> (), sym_visibility="private"} : () -> ()
            |]
    in testCase "external print fn" $ parseMlirOp inputStr @?= Right expected,

    let expected = MkOp [] "builtin.module" [] [] [rgn] [] ([]-->[])
        rgn = MkRegion [
            MkBlock "entry" [] [
                MkOp [] "func.func" [] [] [mainRgn] ["function_type" :^ TypeAttr (MkFuncType [] []), "sym_name" :^ StringAttr "main"] ([]-->[]),
                MkOp [] "func.func" [] [] [f0Rgn] ["function_type" :^ TypeAttr (MkFuncType [] [Index]), "sym_name" :^ StringAttr "get_idx"] ([]-->[])
            ]]
        mainRgn = MkRegion [
            MkBlock "entry" [] [
                MkOp [MkVal Index (MkId 0)] "arith.constant" [] [] [] ["value" :^ IntegerAttr Index 5] ([]-->[Index]),
                MkOp [MkVal Index (MkId 1)] "func.call" [] [] [] ["callee" :^ FlatSymbolRefAttr "get_idx"] ([]-->[Index]),
                MkOp [MkVal Index (MkId (fromInteger (mapVectorisedId 2 0))), MkVal I1 (MkId (fromInteger (mapVectorisedId 2 1)))] "arith.addui_extended" [MkVal Index (MkId 0), MkVal Index (MkId 1)] [] [] [] ([Index, Index]-->[Index, I1]),
                MkOp [] "vector.print" [MkVal Index (MkId (fromInteger (mapVectorisedId 2 0)))] [] [] [] ([Index]-->[]),
                MkOp [] "vector.print" [MkVal I1 (MkId (fromInteger (mapVectorisedId 2 1)))] [] [] [] ([I1]-->[]),
                MkOp [] "func.return" [] [] [] [] ([]-->[])
            ]]
        f0Rgn = MkRegion [
            MkBlock "entry" [] [
                MkOp [MkVal Index (MkId 0)] "arith.constant" [] [] [] ["value" :^ IntegerAttr Index 1] ([]-->[Index]),
                MkOp [] "func.return" [MkVal Index (MkId 0)] [] [] [] ([Index]-->[])
            ]]
        inputStr = [s|
            "builtin.module"() ({
                "func.func"() ({
                    %0 = "arith.constant"() {value = 5 : index} : () -> index
                    %1 = "func.call"() {callee = @get_idx} : () -> index
                    %2 : 2 = "arith.addui_extended"(%0, %1) : (index, index) -> (index, i1)
                    "vector.print"(%2#0) : (index) -> ()
                    "vector.print"(%2#1) : (i1) -> ()
                    "func.return"() : () -> ()
                }) {function_type = () -> (), sym_name = "main"} : () -> ()
                "func.func"() ({
                    %0 = "arith.constant"() {value = 1 : index} : () -> index
                    "func.return"(%0) : (index) -> ()
                }) {function_type = () -> index, sym_name = "get_idx"} : () -> ()
            }) : () -> ()
            |]
    in testCase "vectorised values should be parsed correctly" $ parseMlirOp inputStr @?= Right expected
    ]