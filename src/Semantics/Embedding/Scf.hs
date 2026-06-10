{-# LANGUAGE TemplateHaskell, LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances
           , FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE UndecidableInstances #-}
{-# LANGUAGE BangPatterns #-}
{-# LANGUAGE TypeApplications #-}

module Semantics.Embedding.Scf where

import Ast
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.Assignment
import Semantics.Embedding.InterpEffects.BlockCall

import Polysemy
import Control.Lens
import Semantics.Interpreter.Arith

-- the implementer should choose how to merge the two branches together
class (MLIRIntBool a a, MLIRInt a) => MLIRScf a where
    if_ :: (Lattice b) => a () -> (() -> m [b]) -> (() -> m [b]) -> m [b]

data Scf v m a where
    If' :: [Result] -> [ValueId] -> (RegionEmbedding m v) -> (RegionEmbedding m v) -> Scf v m [v]
    ScfYield :: [ValueId] -> Scf v m [v]
makeSem ''Scf

instance ToSem (Scf t) t where
    toSem :: (
        Members '[BlockCall t, Assignment t, Scf t] r
        ) => (Operation -> Sem r [t]) -> (Operation -> Sem r [t]) -> Operation -> Sem r [t]
    toSem bh _ (MkOp rs "scf.if" oprnds [] [ifRgn, elseRgn] _ _) = 
        let ifRgnSem = toSemRegion bh ifRgn
            elseRgnSem = toSemRegion bh elseRgn
        in if' rs (getIds oprnds) ifRgnSem elseRgnSem
    toSem _ rh o = case o ^. name of
        "scf.yield" -> scfYield (getIds $ o ^. operands)
        _ -> rh o