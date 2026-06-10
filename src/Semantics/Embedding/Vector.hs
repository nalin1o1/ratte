{-# LANGUAGE TemplateHaskell, LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances
           , FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Embedding.Vector where

import Ast
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.Assignment

import Control.Lens
import Polysemy
import Prelude hiding (print)

data Vector t m a where
    Print :: [ValueId] -> [Attribute] -> Vector t m [t]
makeSem ''Vector

instance ToSem (Vector t) t where
    toSem :: Members '[Assignment t, Vector t] r =>
        (Operation -> Sem r [t]) ->
        (Operation -> Sem r [t]) ->
        Operation -> Sem r [t]
    toSem _ rh o = case o ^. name of
        "vector.print" -> print (getIds $ o ^. operands) (o ^. attrs)
        _ -> rh o