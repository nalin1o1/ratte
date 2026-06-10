{-# LANGUAGE LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, 
             FlexibleInstances, FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Interpreter.Debug where

import Ast
import AstPrinting
import Semantics.Capabilities.SemTable
import Semantics.ScopedTable

import Polysemy
import Polysemy.State
import Polysemy.Writer
import Polysemy.Fail
import Semantics.Embedding.Debug

debugMsg :: (ShowMLIR v) => [Attribute] -> v -> String
debugMsg atrbs v =
    "Debug: " ++ showMlirTuple atrbs ++ "\n" ++
    "Payload: " ++ showMlir 1 v

interpretDebug :: forall s t (r :: EffectRow) a . (
    ShowMLIR t, HasSem t s, Members '[Writer String, State s, Fail] r)
    => Sem (Debug t ': r) a -> Sem r a
interpretDebug = interpret $ \case
    ShowEnv atrbs -> do
        tab :: ScopedTable ValueId t <- getSemStore <$> get
        tell (debugMsg atrbs tab)
        pure []
    ErrorEnv atrbs -> do
        tab :: ScopedTable ValueId t <- getSemStore <$> get
        error (debugMsg atrbs tab)