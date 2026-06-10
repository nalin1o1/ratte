{-# LANGUAGE TemplateHaskell, LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances
           , FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Embedding.Func where

import Ast
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.BlockCall
import Semantics.Embedding.InterpEffects.Assignment

import Control.Lens
import Polysemy

data Func v m a where
    Func :: (RegionEmbedding m v) -> [Attribute] -> Func v m [v]
    Call :: [Result] -> [ValueId] -> [Attribute] -> Func v m [v]
    Return' :: [ValueId] -> Func v m [v]
makeSem ''Func

-- interpret the Func operations, with types into `t`
instance ToSem (Func t) t where
    toSem :: (Members '[BlockCall t, Assignment t, Func t] r) =>
        (Operation -> Sem r [t]) ->
        (Operation -> Sem r [t]) ->
        Operation -> Sem r [t]
    -- fns with a body, its region has to have at least one block
    toSem bh _ (MkOp _ "func.func" _ _ [MkRegion (b:bs)] atrbs _) = 
        let rgn = MkRegion (b:bs) in func (toSemRegion bh rgn) atrbs
    toSem _ rh o = case o ^. name of 
        "func.call" -> call (o ^. results) (getIds $ o ^. operands) (o ^. attrs)
        "func.return" -> return' (getIds $ o ^. operands)
        _ -> rh o