{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE RankNTypes #-}
{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE TypeSynonymInstances #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE InstanceSigs #-}

module Semantics.Capabilities.ConcreteTypeEnv where

import qualified Data.Map as Map

import Ast

import Semantics.ScopedTable
import Semantics.Capabilities.SemTable
import Control.Lens hiding (matching)
import Constraint
import Data.Maybe
import AstPrinting
import Semantics.Embedding.Base

-- this information can also be derived from the interpreter, if available
data ConcreteType = CT { concreteShape :: [Int], underlyingType :: Type } | Other Type
type ConcreteTypeEnv = ScopedTable ValueId ConcreteType

instance ShowMLIR ConcreteType where
    showMlir :: Int -> ConcreteType -> String
    showMlir _ (CT cs ty) = showMlir 0 ty ++ show cs 
    showMlir _ (Other ty) = showMlir 0 ty

class (HasSemTable ValueId ConcreteType s) => HasConcreteTypeEnv s where
    concreteTypeEnvSem :: MOperation -> s -> s
    concreteTypeEnvSem = generalise evalConcreteTypeEnvSem

isCompoundType :: ConcreteType -> Bool
isCompoundType CT {} = True
isCompoundType _ = False

evalConcreteTypeEnvSem :: Operation -> ConcreteTypeEnv -> ConcreteTypeEnv
evalConcreteTypeEnvSem o tenv = case o ^. name of
    "tensor.cast" -> addCastResult (head . getIds $ o ^. operands) (head $ o ^. results) tenv
    _ -> foldr ((.) . recordAsIs) id (o ^. results) tenv -- otherwise just record the types as is 
    where
        recordAsIs :: Result -> ConcreteTypeEnv -> ConcreteTypeEnv
        recordAsIs (MkVal ty vid) = insert vid (toConcreteType ty)

isConcreteType :: Type -> Bool
isConcreteType (MkTensorType ts _) = isJust $ getConcreteShape ts
isConcreteType MkT {} = False
isConcreteType MkFuncType {} = False

getConcreteShape :: Shape [Dimension] -> Maybe [Int]
getConcreteShape (C tShape) = extractConcreteShape tShape
getConcreteShape _ = Nothing

toConcreteType :: Type -> ConcreteType
toConcreteType (MkTensorType ts tEl) =
    case getConcreteShape ts of
        Just cs -> CT cs tEl
        Nothing -> error "toConcreteType: MkTensorType -> not a concrete shape"
toConcreteType ty = Other ty

isConcreteTensorType :: Type -> Bool
isConcreteTensorType ty = isConcreteType ty && isTensorType ty

addCastResult :: ValueId -> Result -> ConcreteTypeEnv -> ConcreteTypeEnv
addCastResult _ _ Nil = error "adding result to empty scope (nowhere to add results to!)"
addCastResult castedFrom r tenv =
    let newEntry = if isConcreteType (valType r) then toConcreteType (valType r) else tenv ! castedFrom
    in curr .~ Map.insert (valName r) newEntry (tenv ^. curr) $ tenv