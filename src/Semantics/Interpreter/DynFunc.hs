{-# LANGUAGE LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, 
             FlexibleInstances, FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE TypeApplications #-}

module Semantics.Interpreter.DynFunc where

import Ast
import Semantics.Interpreter.Vector as Vector
import Semantics.Embedding.DynFunc

import Polysemy
import Polysemy.Fail
import AstPrinting
import Polysemy.Writer
import Semantics.Interpreter.Arith
import Data.Sum
import Semantics.Interpreter.Loops
import Data.List
import Semantics.Embedding.Base
import Semantics.Embedding.Func
import Semantics.Embedding.InterpEffects.FunctionTable

printMemref :: forall tX tXTensor t ts (r :: EffectRow) . (
    t ~ MLIRTypes ts, '[tX, tXTensor] :<: ts,
    CompoundStorage tX tXTensor,
    ShowMLIR t, Printable t, Members '[Writer String, Fail] r)
    => String -> [t] -> Sem r [t]
printMemref fnName = \case
        [t] -> case project t of
            Just (tv :: tXTensor ()) ->
                let sizes = getShape @tX @tXTensor tv
                    offset = getOffset @tX @tXTensor tv
                    strides = getStrides @tX @tXTensor tv
                    rank = length sizes
                in do
                    tell $
                        "Unranked Memref base@ = 0x000000000000 rank = " ++ show rank ++
                        " offset = " ++ show offset ++
                        " sizes = " ++ showSpacedList sizes ++
                        " strides = " ++ showSpacedList strides ++
                        " data = \n"
                    tell (printVal t ++ "\n")
                    return []
            Nothing -> fail $ "func.func @" ++ fnName ++ ": expected tensor-type argument, got: " ++ showMlir 0 t
        _ -> fail $ "func.func @" ++ fnName ++ ": wrong number (expected 1) of arguments."
    where
        showSpacedList :: Show a => [a] -> String
        showSpacedList as = "[" ++ intercalate ", " (map show as) ++ "]"

-- must be interpreted _just_ before Func
interpretDynFunc :: forall tX tXTensor t ts (r :: EffectRow) a . (
    MLIRInt tX, CompoundStorage tX tXTensor,
    t ~ MLIRTypes ts, '[tX, tXTensor] :<: ts,
    ShowMLIR t, Printable t,
    Members '[FunctionTable [t], Writer String, Fail] r)
    => Sem (DynFunc t ': Func t ': r) a -> Sem (Func t ': r) a
interpretDynFunc = interpret $ \case
    DynFunc attrbs -> case attrbs `getAttr'` "sym_name" of
        Just (StringAttr ('p':'r':'i':'n':'t':'M':'e':'m':'r':'e':'f':rest)) ->
            let fnName = "printMemref" ++ rest
            in addFunc fnName (printMemref @tX @tXTensor fnName) >> return []
        _ -> fail "DynFunc: unrecognised dynamic function name"