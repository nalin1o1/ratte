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

module Semantics.Embedding.InterpEffects.Scope where

import Polysemy

data RegionType = Standard | IsolatedFromAbove deriving (Show, Eq)

-- a stack of symbol tables: look down for the parent's symbols
instance Semigroup RegionType where
    (<>) :: RegionType -> RegionType -> RegionType
    Standard <> Standard = Standard
    _ <> _ = IsolatedFromAbove
instance Monoid RegionType where
    mempty :: RegionType
    mempty = Standard

data Scope m a where
    WithinScope :: RegionType -> m a -> Scope m a
    EnterScope :: RegionType -> Scope m ()
    ExitScope :: Scope m ()
makeSem ''Scope