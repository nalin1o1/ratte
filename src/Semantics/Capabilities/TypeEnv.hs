{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE RecordWildCards #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE RankNTypes #-}
{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE TypeSynonymInstances #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE ConstrainedClassMethods #-}

module Semantics.Capabilities.TypeEnv where

import Control.Monad.State.Class

-- future optimisation: Map.filter is O(n) and is called a lot.
-- can use a more efficient data structure to improve performance
import qualified Data.Map as Map

import Ast

import Semantics.ScopedTable
import Semantics.Capabilities.SemTable
import Semantics.Capabilities.VarId
import MLIRGen
import Control.Lens hiding (matching)

type TypeEnv = ScopedTable ValueId Type
class (HasSemTable ValueId Type s) => HasTypeEnv s where
    withTypeEnvSems :: MonadState s m => m MOperation -> m MOperation
    withTypeEnvSems ig = do
        mop <- ig 
        let ress = collectValsAndTypes mop
            modifications = foldr (\r fn -> extends r . fn) id ress
        modifySem modifications
        return mop
        where 
            collectValsAndTypes :: MOperation -> [Result]
            collectValsAndTypes (Single MkOp {..}) = _results
            collectValsAndTypes (Seq ops) = concatMap collectValsAndTypes ops
            extends :: Result -> TypeEnv -> TypeEnv
            extends _ Nil = error "adding result to empty scope (nowhere to add results to!)"
            -- MkTypeEnv {_curr=Map.singleton (valName r) (valType r), _parent=Nil}
            extends r tenv = curr .~ Map.insert (valName r) (valType r) (tenv ^. curr) $ tenv

    -- this evaluates semantics immediately
    value :: (HasVarId s, MonadState s m) => Type -> m Value
    value ty = do
        vid <- getFreshValId
        putInto vid ty
        return $ MkVal ty vid

    values :: (HasVarId s, MonadState s m) => [Type] -> m [Value]
    values = mapM value

    valIdsOfTypes :: [Type] -> MLIRGen s [ValueId]
    valIdsOfTypes = mapM chooseKeyWithValueUnsafe

    valIdOfType :: Type -> MLIRGen s ValueId
    valIdOfType = chooseKeyWithValueUnsafe

    valOfType :: Type -> MLIRGen s Value
    valOfType ty = MkVal ty <$> chooseKeyWithValueUnsafe ty

    valsOfTypes :: [Type] -> MLIRGen s [Value]
    valsOfTypes = mapM valOfType