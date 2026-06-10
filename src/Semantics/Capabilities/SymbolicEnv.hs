{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE RankNTypes #-}
{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE InstanceSigs #-}

module Semantics.Capabilities.SymbolicEnv where

import Control.Monad.State.Class

import Ast

import Semantics.ScopedTable
import Semantics.Capabilities.SemTable
import Data.Sum
import AstPrinting

type SymbolicEnv t = ScopedTable ValueId t

class Symbolic v where
    symVar :: Type -> Maybe v

instance Symbolic (Sum '[] a) where
    symVar :: Type -> Maybe (Sum '[] a)
    symVar _ = Nothing

instance (Symbolic (t a), Symbolic (Sum ts a)) => Symbolic (Sum (t ': ts) a) where
    symVar :: Type -> Maybe (Sum (t ': ts) a)
    symVar ty = case symVar @(t a) ty of 
        Just v -> Just $ inject v
        Nothing -> weaken <$> symVar @(Sum ts a) ty

class (HasSemTable ValueId t s, Symbolic t) => HasSymbolicEnv t s where
    saveSymbolic :: MonadState s m => Value -> m ()
    saveSymbolic (MkVal vty vid) = 
        case symVar vty of
            Just v -> putInto @ValueId @t @s vid v
            Nothing -> error $ "no symbolic variable for type " ++ showMlir 0 vty