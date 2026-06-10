{-# LANGUAGE TemplateHaskell, LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances
           , FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Embedding.Debug where

import Ast
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.Assignment

import Polysemy

data Debug v m a where
    ShowEnv :: [Attribute] -> Debug v m [v]
    ErrorEnv :: [Attribute] -> Debug v m [v]
makeSem ''Debug

-- interpret the Debug operations, with types into `t`
instance ToSem (Debug t) t where
    toSem :: (Members '[Assignment t, Debug t] r) =>
        (Operation -> Sem r [t]) ->
        (Operation -> Sem r [t]) ->
        Operation -> Sem r [t]
    -- fns with a body
    toSem _ _ (MkOp _ "debug.show_env" _ _ _ atrbs _) = showEnv atrbs
    toSem _ _ (MkOp _ "debug.error_env" _ _ _ atrbs _) = errorEnv atrbs
    toSem _ rh o = rh o