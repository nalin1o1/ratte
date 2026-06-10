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

module Semantics.Embedding.InterpEffects.Assignment where

import Polysemy
import Polysemy.Internal.Tactics

import Ast

data Assignment t m a where
    Assign :: ValueId -> t -> Assignment t m [t]
    MultiAssign :: [ValueId] -> [t] -> Assignment t m [t]
    AssignValue :: Value -> t -> Assignment t m [t]
    MultiAssignValue :: [Value] -> [t] -> Assignment t m [t]
    SafeAssignValue :: Value -> Either String t -> Assignment t m [t]
    ReadVal :: [ValueId] -> Assignment t m [t]
makeSem ''Assignment

(^::=) :: (Member (Assignment t) r) => ValueId -> t -> Sem r [t]
(^::=) = assign

(^::=*) :: (Member (Assignment t) r) => [ValueId] -> [t] -> Sem r [t]
(^::=*) = multiAssign

(^::=*#) :: (Member (Assignment t) r, Functor f) =>
    [ValueId] -> [t] -> Sem (Tactics f m (e : r) : r) (f [t])
ress ^::=*# ts = raise (ress ^::=* ts) >>= pureT

(^:=) :: (Member (Assignment t) r) => Value -> t -> Sem r [t]
(^:=) = assignValue

(^:=#) :: (Member (Assignment t) r, Functor f) =>
    Value -> t -> Sem (Tactics f m (e : r) : r) (f [t])
res ^:=# t = raise (res ^:= t) >>= pureT

(^:=*) :: (Member (Assignment t) r) => [Value] -> [t] -> Sem r [t]
(^:=*) = multiAssignValue

(^:=*#) :: (Member (Assignment t) r, Functor f) =>
    [Value] -> [t] -> Sem (Tactics f m (e : r) : r) (f [t])
ress ^:=*# ts = raise (ress ^:=* ts) >>= pureT

(^:=?) :: Member (Assignment t) r => Value -> Either String t -> Sem r [t]
(^:=?) = safeAssignValue

infix 2 ^:=
infix 2 ^:=?
infix 2 ^:=*