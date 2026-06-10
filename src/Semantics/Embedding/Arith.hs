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

module Semantics.Embedding.Arith where

import Ast
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.Assignment
import Semantics.Embedding.InterpEffects.BlockCall

import Control.Lens
import Polysemy

-- data ArithConstant t m a where
--     Constant :: [Result] -> [Attribute] -> ArithConstant t m [t]
-- deriving instance Show (ArithConstant t m a)
-- makeSem ''ArithConstant

data Arith t m a where
    Constant :: [Result] -> [Attribute] -> Arith t m [t]
    Addi :: [Result] -> [ValueId] -> Arith t m [t]
    Subi :: [Result] -> [ValueId] -> Arith t m [t]
    Muli :: [Result] -> [ValueId] -> Arith t m [t]
    MulsiExtended :: [Result] -> [ValueId] -> Arith t m [t]
    MuluiExtended :: [Result] -> [ValueId] -> Arith t m [t]
    Divsi :: [Result] -> [ValueId] -> Arith t m [t]
    CeilDivsi :: [Result] -> [ValueId] -> Arith t m [t]
    FloorDivsi :: [Result] -> [ValueId] -> Arith t m [t]
    Remsi :: [Result] -> [ValueId] -> Arith t m [t]
    Divui :: [Result] -> [ValueId] -> Arith t m [t]
    CeilDivui :: [Result] -> [ValueId] -> Arith t m [t]
    Remui :: [Result] -> [ValueId] -> Arith t m [t]
    Extsi :: [Result] -> [ValueId] -> Arith t m [t]
    Extui :: [Result] -> [ValueId] -> Arith t m [t]
    Trunci :: [Result] -> [ValueId] -> Arith t m [t]
    Andi :: [Result] -> [ValueId] -> Arith t m [t]
    Ori :: [Result] -> [ValueId] -> Arith t m [t]
    Xori :: [Result] -> [ValueId] -> Arith t m [t]
    Minui :: [Result] -> [ValueId] -> Arith t m [t]
    Maxui :: [Result] -> [ValueId] -> Arith t m [t]
    Minsi :: [Result] -> [ValueId] -> Arith t m [t]
    Maxsi :: [Result] -> [ValueId] -> Arith t m [t]
deriving instance Show (Arith t m a)
makeSem ''Arith

data ArithBool t m a where
    AdduiExtended :: [Result] -> [ValueId] -> ArithBool t m [t]
    Cmpi' :: [Result] -> Value -> Value -> [Attribute] -> ArithBool t m [t]
    Select :: [Result] -> Value -> [ValueId] -> ArithBool t m [t]
    Shli :: [Result] -> [ValueId] -> ArithBool t m [t]
    Shrsi :: [Result] -> [ValueId] -> ArithBool t m [t]
    Shrui :: [Result] -> [ValueId] -> ArithBool t m [t]
deriving instance Show (ArithBool t m a)
makeSem ''ArithBool

data ArithCast t m a where
    IndexCast :: [Result] -> [ValueId] -> ArithCast t m [t]
    IndexCastui :: [Result] -> [ValueId] -> ArithCast t m [t]
deriving instance Show (ArithCast t m a)
makeSem ''ArithCast

arithConstantAttrb :: [Attribute] -> Bool
arithConstantAttrb ["value" :^ IntegerAttr _ _] = True
arithConstantAttrb ["value" :^ FloatAttr _ _] = True
arithConstantAttrb _ = False

instance ToSem (Arith t) t where
    toSem :: Member (Arith t) r =>
        (Operation -> Sem r [t]) ->
        (Operation -> Sem r [t]) ->
        Operation -> Sem r [t]
    toSem _ rh o = case o ^. name of
        "arith.constant" ->
            if arithConstantAttrb (o ^. attrs)
                then constant (o ^. results) (o ^. attrs)
                else rh o
        "arith.addi" -> addi (o ^. results) (getIds $ o ^. operands)
        "arith.subi" -> subi (o ^. results) (getIds $ o ^. operands)
        "arith.muli" -> muli (o ^. results) (getIds $ o ^. operands)
        "arith.mulsi_extended" -> mulsiExtended (o ^. results) (getIds $ o ^. operands)
        "arith.mului_extended" -> muluiExtended (o ^. results) (getIds $ o ^. operands)
        "arith.divsi" -> divsi (o ^. results) (getIds $ o ^. operands)
        "arith.ceildivsi" -> ceilDivsi (o ^. results) (getIds $ o ^. operands)
        "arith.floordivsi" -> floorDivsi (o ^. results) (getIds $ o ^. operands)
        "arith.remsi" -> remsi (o ^. results) (getIds $ o ^. operands)
        "arith.divui" -> divui (o ^. results) (getIds $ o ^. operands)
        "arith.ceildivui" -> ceilDivui (o ^. results) (getIds $ o ^. operands)
        "arith.remui" -> remui (o ^. results) (getIds $ o ^. operands)
        "arith.extsi" -> extsi (o ^. results) (getIds $ o ^. operands)
        "arith.extui" -> extui (o ^. results) (getIds $ o ^. operands)
        "arith.trunci" -> trunci (o ^. results) (getIds $ o ^. operands)
        "arith.andi" -> andi (o ^. results) (getIds $ o ^. operands)
        "arith.ori" -> ori (o ^. results) (getIds $ o ^. operands)
        "arith.xori" -> xori (o ^. results) (getIds $ o ^. operands)
        "arith.minui" -> minui (o ^. results) (getIds $ o ^. operands)
        "arith.maxui" -> maxui (o ^. results) (getIds $ o ^. operands)
        "arith.minsi" -> minsi (o ^. results) (getIds $ o ^. operands)
        "arith.maxsi" -> maxsi (o ^. results) (getIds $ o ^. operands)
        _ -> rh o

instance ToSem (ArithBool t) t where
    toSem :: Member (ArithBool t) r =>
        (Operation -> Sem r [t]) ->
        (Operation -> Sem r [t]) ->
        Operation -> Sem r [t]
    toSem _ rh o = case o ^. name of
        "arith.addui_extended" -> adduiExtended (o ^. results) (getIds $ o ^. operands)
        "arith.cmpi" -> cmpi' (o ^. results) ((o ^. operands) !! 0) ((o ^. operands) !! 1) (o ^. attrs)
        "arith.select" -> select (o ^. results) (head $ o ^. operands) (tail $ getIds $ o ^. operands)
        "arith.shli" -> shli (o ^. results) (getIds $ o ^. operands)
        "arith.shrsi" -> shrsi (o ^. results) (getIds $ o ^. operands)
        "arith.shrui" -> shrui (o ^. results) (getIds $ o ^. operands)
        _ -> rh o

instance ToSem (ArithCast t) t where
    toSem :: Member (ArithCast t) r =>
        (Operation -> Sem r [t]) ->
        (Operation -> Sem r [t]) ->
        Operation -> Sem r [t]
    toSem _ rh o = case o ^. name of
        "arith.index_cast" -> indexCast (o ^. results) (getIds $ o ^. operands)
        "arith.index_castui" -> indexCastui (o ^. results) (getIds $ o ^. operands)
        _ -> rh o

embedArith :: forall t (r :: EffectRow). (
    Members '[BlockCall t, Arith t, ArithCast t, ArithBool t, Assignment t] r
    ) => (Operation -> Sem r [t]) -> (Operation -> Sem r [t]) -> (Operation -> Sem r [t])
embedArith r =
      toSem @(Arith t) r
    . toSem @(ArithBool t) r
    . toSem @(ArithCast t) r