
{-# LANGUAGE FlexibleContexts #-}
{-# OPTIONS_GHC -Wall #-}

module Dialect.Scf where

import qualified Data.Map as Map
import qualified Data.Set as Set

import Ast
import MLIRGen
import Dialect.Builtin
import Dialect.General
import Semantics.Capabilities
import Semantics.ScopedTable
import Semantics.Embedding.InterpEffects.Scope
import Utils

makeYieldOp :: (HasVarId s, HasTypeEnv s) => [Value] -> MLIRGen s MOperation
makeYieldOp vals = Single <$> operation "scf.yield" vals [] (map valType vals-->[]) []

-- ASSERT: bodyOps must use the "TypeEnv" semantics (but not full semantics)
-- this can may be encoded within the type of the MLIRGen, maybe a tag that indicates the TypeEnv
-- is being used (i.e. new variables will record their types in the TypeEnv)
genScfIf :: (HasVarId s, HasTypeEnv s, Scoping s) => MLIRGen s [MOperation] -> MLIRGen s MOperation
genScfIf bodyOps = retrying 3 (return noOp) $ do
    (r1TEnv, r1Ops) <- regionTrait Standard $ do
        ops1 <- bodyOps
        ((,) . currentScope <$> getVisible) <*> return ops1
    (r2TEnv, r2Ops) <- regionTrait Standard $ do
        ops2 <- bodyOps
        ((,) . currentScope <$> getVisible) <*> return ops2
    let r1Tys = Map.elems r1TEnv
        t2Tys = Map.elems r2TEnv
        commonTys = Set.toList $ Set.intersection (Set.fromList r1Tys) (Set.fromList t2Tys)
    if null commonTys
        then return Nothing
        else do
            retTys <- chooseSome (1, 3) commonTys
            -- select types such that they match the ith elem of retTys
            let r1RetVals = [Map.keys $ Map.filter (retTy==) r1TEnv | retTy <- retTys]
                r2RetVals = [Map.keys $ Map.filter (retTy==) r2TEnv | retTy <- retTys]
            r1Vals <- zipWith MkVal retTys <$> mapM elementsM r1RetVals
            r2Vals <- zipWith MkVal retTys <$> mapM elementsM r2RetVals
            cond <- valOfType I1
            Just . Single <$> operation "scf.if" [cond] [] ([I1]-->retTys) [
                  region Standard [block "bb0" [] (return r1Ops <++> return <$> makeYieldOp r1Vals)]
                , region Standard [block "bb0" [] (return r2Ops <++> return <$> makeYieldOp r2Vals)]]