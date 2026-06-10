{-# LANGUAGE TemplateHaskell, LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances
           , FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE TypeApplications #-}

module Semantics.Embedding.DynFunc where

import Ast

import Polysemy
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.Assignment

data DynFunc v m a where
    DynFunc :: [Attribute] -> DynFunc v m [v]
makeSem ''DynFunc

instance ToSem (DynFunc t) t where
    toSem :: (Members '[Assignment t, DynFunc t] r) =>
        (Operation -> Sem r [t]) ->
        (Operation -> Sem r [t]) ->
        Operation -> Sem r [t]
    toSem _ _ (MkOp _ "func.func" _ _ [MkRegion []] atrbs _) = dynFunc atrbs
    toSem _ rh o = rh o