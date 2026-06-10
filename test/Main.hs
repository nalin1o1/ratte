{-# LANGUAGE ScopedTypeVariables #-}

module Main (main) where

import Test.Tasty
import Generation
import Interpreter.ArithFuncScf
import Semantics
import Parser
import Interpreter.LinAlg
import Interpreter.Tensor

main :: IO ()
main = defaultMain tests

tests :: TestTree
tests = testGroup "generation tests" [
    stateQueryProps, 
    linAlgTests, 
    funcFuncTests, 
    arithSemanticsTests, 
    linAlgSemanticsTests, 
    linAlgInterpreterTests, 
    tensorSemanticsTests, 
    parserTests, 
    scopingTests]