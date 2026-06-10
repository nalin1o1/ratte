{-# LANGUAGE TemplateHaskell, LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances
           , FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE TypeApplications #-}

module Semantics.Embedding.LinAlg where

import Ast

import Polysemy
import AstPrinting

import Prelude as P
import Control.Lens hiding (ix, from)
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.Assignment
import Semantics.Embedding.InterpEffects.BlockCall

-- for linalg.generic operations, the loop bounds are inferred from the affine maps.
-- outputs of the affine map is the memory access, which must always be in range
-- requirements for the affine map expression:
-- - because the expression is used for range, it must be inspectable, therefore it should
--      be a deep embedding
-- - we can probably do some rearranging of the expressions to get the bounds, but that's 
--      for the future
data LinAlg v m a where
    Generic :: [Result] -> (RegionEmbedding m v) -> [ValueId] -> [Attribute] -> OperationT -> LinAlg v m [v]
    LinAlgYield :: [ValueId] -> LinAlg v m [v]
makeSem ''LinAlg

instance Show (LinAlg t m a) where
    show (Generic rs _ oprnds atrbs _) = showResult rs ++ "linalg.generic " ++ showMlirTuple oprnds ++ " " ++ showMlirTuple atrbs
    show (LinAlgYield oprnds) = "linalg.yield " ++ showMlirTuple oprnds

instance ToSem (LinAlg t) t where
    toSem :: (Members '[BlockCall t, Assignment t, LinAlg t] r) =>
        (Operation -> Sem r [t]) ->
        (Operation -> Sem r [t]) ->
        Operation -> Sem r [t]
    toSem bh _ (MkOp rs "linalg.generic" oprnds _ [rgn] atrbs opTy) = generic rs (toSemRegion bh rgn) (getIds oprnds) atrbs opTy
    toSem _ rh o = case o ^. name of
        "linalg.yield" -> linAlgYield (getIds $ o ^. operands)
        _ -> rh o