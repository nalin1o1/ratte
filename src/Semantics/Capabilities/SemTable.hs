{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE TypeSynonymInstances #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Capabilities.SemTable where

import Ast
import AstPrinting
import MLIRGen
import Semantics.ScopedTable
import Utils

import qualified Data.Set as Set

import qualified Control.Monad.State.Class as S

import Debug.Trace
import Control.Monad

-- State s has semantics
-- TODO: below is a lens, is it a useful observation though?
class HasSemTable x y s where
    getSemStore :: s -> ScopedTable x y

    putSemStore :: ScopedTable x y -> s -> s

    getSemStoreVisible :: s -> ScopedTable x y
    getSemStoreVisible = mlirVisible . getSemStore

    modifySemStore :: (ScopedTable x y -> ScopedTable x y) -> s -> s
    modifySemStore f s = putSemStore (f $ getSemStore s) s

    useSem :: S.MonadState s m => m (ScopedTable x y)
    useSem = getSemStore <$> S.get

    putSem :: S.MonadState s m => ScopedTable x y -> m ()
    putSem = S.modify . putSemStore

    modifySem :: S.MonadState s m => (ScopedTable x y -> ScopedTable x y) -> m ()
    modifySem f = useSem >>= putSem . f

    putMany :: (Ord x, S.MonadState s m) => [x] -> [y] -> m ()
    putMany = zipWithM_ putInto

    putInto :: (S.MonadState s m, Ord x) => x -> y -> m ()
    putInto x y = do
        currEnv :: ScopedTable x y <- useSem
        putSem $ insert x y currEnv

    putIntoWith :: (S.MonadState s m, Ord x) => (y -> y -> y) -> x -> y -> m ()
    putIntoWith f x y = do
        currEnv :: ScopedTable x y <- useSem
        putSem $ insertWith f x y currEnv

    keysWhere :: (S.MonadState s m, Ord x) => (x -> y -> Bool) -> m [x]
    keysWhere p = keysWhere' <$> getVisible <*> pure p

    valueOf :: (S.MonadState s m, Ord x) => x -> m (Maybe y)
    valueOf x = do
        currEnv :: ScopedTable x y <- useSem
        return $ lookupVisible x currEnv

    valueOfUnsafe :: (Ord x, ShowMLIR x) => x -> MLIRGen s y
    valueOfUnsafe x = do
        mv <- valueOf x
        case mv of
            Just v -> return v
            Nothing -> genError $ "no value of <" ++ showMlir 0 x ++ "> found."

    getVisible :: (S.MonadState s m, Ord x) => m (ScopedTable x y)
    getVisible = mlirVisible <$> useSem

    chooseKeyWhere :: (Ord x) => (x -> y -> Bool) -> MLIRGen s (Maybe x)
    chooseKeyWhere p = do
        xs <- keysWhere p
        case xs of
            [] -> return Nothing
            _ -> Just <$> elementsM xs

    chooseKeyWithValueWhere :: (Ord x) => (y -> Bool) -> MLIRGen s (Maybe x)
    chooseKeyWithValueWhere p = chooseKeyWhere (\_ y -> p y)

    chooseAnyKey :: (Ord x) => MLIRGen s x
    chooseAnyKey = do
        tab :: ScopedTable x y <- useSem
        elementsM (keys tab)

    valuesWhere :: Ord x => (y -> Bool) -> MLIRGen s [y]
    valuesWhere cond = do
        tenv :: ScopedTable x y <- getVisible
        return $ tenv `valuesWhere'` cond

    chooseValueWhereUnsafe :: (ShowMLIR x, ShowMLIR y, Ord x) => (y -> Bool) -> MLIRGen s y
    chooseValueWhereUnsafe cond = do
        matches <- valuesWhere @x @y @s cond
        if not $ null matches
            then elementsM matches
            else genSemError @x @y "chooseValueWhereUnsafe: no matches found."

    chooseValueWhere :: (ShowMLIR x, ShowMLIR y, Ord x) => (y -> Bool) -> MLIRGen s (Maybe y)
    chooseValueWhere cond = do
        matches <- valuesWhere @x @y @s cond
        if not $ null matches
            then Just <$> elementsM matches
            else return Nothing

    chooseKeyWithValue :: (Ord x, Eq y) => y -> MLIRGen s (Maybe x)
    chooseKeyWithValue v = do
        sem <- getVisible
        let vals = keysWhere' sem (\_ y -> y==v)
        case vals of
            [] -> return Nothing
            _ -> Just <$> elementsM vals

    chooseKeyWithValueUnsafe :: (Ord x, Eq y, ShowMLIR y) => y -> MLIRGen s x
    chooseKeyWithValueUnsafe v = do
        mv <- chooseKeyWithValue v
        case mv of
            Just vid -> return vid
            Nothing -> genError $ "no value of <" ++ showMlir 0 v ++ "> found."

    generalise :: (Operation -> ScopedTable x y -> ScopedTable x y) -> MOperation -> s -> s
    generalise f mop = modifySemStore (applyToMOp f mop)

    -- ============== ERRORING ==============
    withDebugInfo :: (ShowMLIR x, ShowMLIR y) => (String -> MLIRGen s a) -> String -> MLIRGen s a
    withDebugInfo msgWrapper msg = do
        currFn <- view currentFn
        senv :: ScopedTable x y <- useSem
        msgWrapper ("Debug info: " ++ msg
            ++ "\nCurrent function: " ++ show currFn ++ "\n"
            ++ showTab 1 ++ "Current env = " ++ showMlir 1 senv)

    genSemDebugInfo :: (ShowMLIR x, ShowMLIR y) => String -> MLIRGen s ()
    genSemDebugInfo = withDebugInfo @x @y (`trace` return ())

    genSemError :: (ShowMLIR x, ShowMLIR y) => String -> MLIRGen s a
    genSemError = withDebugInfo @x @y error

-- synonyms for capabilities
class (HasSemTable ValueId t s) => HasSem t s
class (HasSemTable Symbol Type s) => HasFuncEnv s
class (HasSemTable Symbol (Set.Set Symbol) s) => HasFuncCallGraph s