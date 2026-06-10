{-# LANGUAGE LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, 
             FlexibleInstances, FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Interpreter.Func where

import Ast

import Control.Lens
import Polysemy
import Data.Maybe
import AstPrinting
import Semantics.Embedding.Func
import Semantics.Embedding.InterpEffects.Scope
import Semantics.Embedding.InterpEffects.Assignment
import Semantics.Embedding.InterpEffects.FunctionTable
import Semantics.Utils

interpretFunc :: forall t (r :: EffectRow) a . (
    ShowMLIR t,
    Members '[FunctionTable [t], Scope, Assignment t] r)
    => Sem (Func t ': r) a -> Sem r a
interpretFunc = interpretH $ \case
    Func body atrbs ->
        let mFuncName = fromJust $ atrbs `getAttr'` "sym_name"
            fnName = getStrAttr mFuncName
        in do
            fnInit <- bindT body
            let fFn ft = fnInit ft & interpretFunc
            fn <- stripF fFn
            raise (addFunc fnName fn) >> pureT []
    Call rss vargs ["callee" :^ FlatSymbolRefAttr fn] -> do
        args :: [t] <- readVal vargs
        ress :: [t] <- raise $ withinScope IsolatedFromAbove (callFunc fn args)
        rss ^:=*# ress
    Return' vargs -> readVal vargs >>= pureT
    _ -> error "func: unimplemented operation."