{-# LANGUAGE TemplateHaskell, LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances
           , TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE UndecidableInstances #-}
{-# LANGUAGE StandaloneDeriving #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# HLINT ignore "Use head" #-}

module Semantics.Embedding.InterpEffects.FunctionTable where

import Polysemy

import Ast

-- maybe functiontable should store the lower-level effects? by interpreting away the tactics stuff?
-- or just store the function itself, in terms of a raw monad?

-- c stands for the continuation type
-- maybe add a possibility to make function calls through this interface, e.g.
-- CallFunc :: Symbol -> [t] -> FunctionTable c m [t]
data FunctionTable' t c m a where
    AddFunc' :: Symbol -> (t -> c) -> FunctionTable' t c m ()
    CallFunc' :: Symbol -> t -> FunctionTable' t c m c
makeSem ''FunctionTable'

data FunctionTable t m a where
    AddFunc :: Symbol -> (t -> m t) -> FunctionTable t m ()
    CallFunc :: Symbol -> t -> FunctionTable t m t
makeSem ''FunctionTable