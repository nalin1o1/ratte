{-# OPTIONS_GHC -Wall #-}
{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE RecordWildCards #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module MLIRGen where

import Ast

import Control.Lens hiding (view, elements, from, to, (#), matching)

import Data.List hiding (null, insert)
import Prelude hiding (null)

import qualified Control.Monad.Trans.Reader as RT
import Control.Monad.Reader

import qualified Control.Monad.Trans.State.Lazy as STT

import Test.QuickCheck hiding (Result)
import System.Random

import Data.Foldable
import qualified Data.MultiSet as MS
import Utils
import Debug.Trace
import qualified Control.Lens
import Control.Monad.RWS (MonadState)
import Control.Monad.State (MonadState(..))

-- GENERATION
-- IDEA: do this as an effects library: 
-- fuzzer just need a few operations for the eDSL:
{-
    - get global environment
    - get type value
    - get fresh name
    - get legal variables for type
-}

-- IDEA: maybe holes to represent "generate before" relation...

data GenParams = MkGenParams {
    _currentFn :: Maybe Symbol,
    _retries :: Int,
    _debug :: Bool}
makeLenses ''GenParams

initGenParams :: Bool -> GenParams
initGenParams isDebug = MkGenParams {_currentFn=Nothing, _retries=10, _debug=isDebug}

-- MLIRGen a ~= (GenParams, GenContext) -> Gen (a, GenContext)
-- type MLIRGen a = RT.ReaderT GenParams (STT.StateT GenContext Gen) a
-- type MLIRGen s a = RT.ReaderT GenParams (STT.StateT s Gen) a

newtype MLIRGen s a = MLIRGen { getMLIRGen :: (RT.ReaderT GenParams (STT.StateT s Gen)) a }
instance Functor (MLIRGen s) where
    fmap f (MLIRGen ma) = MLIRGen $ fmap f ma
instance Applicative (MLIRGen s) where
    pure = MLIRGen . pure
    (MLIRGen f) <*> (MLIRGen a) = MLIRGen $ f <*> a
instance Monad (MLIRGen s) where
    (MLIRGen ma) >>= f = MLIRGen $ ma >>= getMLIRGen . f

instance MonadState s (MLIRGen s) where
    get = MLIRGen $ lift STT.get
    put = MLIRGen . lift . STT.put

instance MonadReader GenParams (MLIRGen s) where
    ask = MLIRGen RT.ask
    local f (MLIRGen ma) = MLIRGen $ RT.local f ma

instance MonadFail (MLIRGen s) where
    fail :: String -> MLIRGen s a
    fail = error

liftGen :: Gen a -> MLIRGen s a
liftGen = MLIRGen . lift . lift

execMLIRGen :: MLIRGen s a -> GenParams -> s -> Gen (a, s)
execMLIRGen (MLIRGen ma) gp = STT.runStateT (RT.runReaderT ma gp)

runMLIRGen :: MLIRGen s a -> GenParams -> s -> Gen a
runMLIRGen (MLIRGen ma) gp = STT.evalStateT (RT.runReaderT ma gp)

modify :: (s -> s) -> MLIRGen s ()
modify = MLIRGen . lift . STT.modify

view :: Getting a GenParams a -> MLIRGen s a
view = MLIRGen . Control.Lens.view

arbitrary :: Arbitrary a => MLIRGen s a
arbitrary = liftGen Test.QuickCheck.arbitrary

instance MonadFail Gen where
    fail :: String -> Gen a
    fail = error

-- =========== CONVENIENT FUNCTIONS FOR RANDOM ALGORITHMS ===========
chooseN :: [a] -> Int -> MLIRGen s [a]
chooseN ls n = replicateM n (elementsM ls)

-- chooseN, but without replacement
chooseN' :: (Ord a) => [a] -> Int -> MLIRGen s [a]
chooseN' ls n' =
    let choose_MS :: MS.MultiSet a -> MLIRGen s a
        choose_MS ms = frequencyM $ map (\(e, freq) -> (freq, return e)) (MS.toOccurList ms)
        chooseN_MS :: ( Ord a) => MS.MultiSet a -> Int -> MLIRGen s [a]
        chooseN_MS ms n
            | n > 0 = do
                a <- choose_MS ms
                as <- chooseN_MS (MS.delete a ms) (n-1)
                return (a : as)
            | otherwise = return []
    in chooseN_MS (MS.fromList ls) n'

anythingBut :: (Eq a, Random a) => Int -> [a] -> Gen a
anythingBut 0 _ = error "anythingBut: unable to generate anything but the given values."
anythingBut tries vs = do
    x <- chooseAny
    if x `elem` vs then anythingBut (tries - 1) vs else return x

execOnceIn :: Int -> a -> MLIRGen s a -> MLIRGen s a
execOnceIn nTimes fallback cmd = do
    x <- chooseIntM (1, nTimes)
    if x == 1
        then cmd
        else return fallback

-- =========== REPLACEMENT FUNCTIONS FOR QUICKCHECK =========== 
chooseIntM :: (Int, Int) -> MLIRGen s Int
chooseIntM r = liftGen $ chooseInt r

chooseIntegerM :: (Integer, Integer) -> MLIRGen s Integer
chooseIntegerM r = liftGen $ chooseInteger r

anythingButM :: (Eq a, Random a) => Int -> [a] -> MLIRGen s a
anythingButM tries vs = liftGen $ anythingBut tries vs

elementsM :: [a] -> MLIRGen s a
elementsM ls = if null ls
    then genError "elementsM called on []"
    else (liftGen . elements) ls

vectorOfM :: MLIRGen s a -> Int -> MLIRGen s [a]
vectorOfM mg l
    | l > 0 = (:) <$> mg <*> vectorOfM mg (l-1)
    | otherwise = return []

oneOfM :: [MLIRGen s a] -> MLIRGen s a
oneOfM [] = genError "oneOfM called on []"
oneOfM gs = liftGen (choose (0, length gs - 1)) >>= (gs !!)

frequencyM :: [(Int, MLIRGen s a)] -> MLIRGen s a
frequencyM freqs =
    let sampleSpace = concat [replicate i g | (i, g) <- freqs]
    in oneOfM sampleSpace

suchThatM :: MLIRGen s a -> (a -> Bool) -> MLIRGen s a
ma `suchThatM` p = do
    r <- view retries
    try r ma p
    where
        try :: Int -> MLIRGen s a -> (a -> Bool) -> MLIRGen s a
        try u ma' p'
            | 0 < u = do
                a <- ma'
                if p' a
                    then return a
                    else try (u-1) ma' p'
            | otherwise = genError "generation failed: cannot satisfy property."

sublistOfM :: [a] -> MLIRGen s [a]
sublistOfM = liftGen . sublistOf

-- ============ Useful generation library functions ============
retrying :: Int -> MLIRGen s a -> MLIRGen s (Maybe a) -> MLIRGen s a
retrying 0 fallback _ = trace "WARNING: unable to generate operation, generating fallback instead." fallback
retrying n fallback ma = do
    res <- ma
    case res of
        Just a -> return a
        Nothing -> retrying (n-1) fallback ma

chooseSome :: (Int, Int) -> [a] -> MLIRGen s [a]
chooseSome (lo, hi) is = do
    n <- chooseIntM (lo, hi)
    replicateM n $ elementsM is


-- ============ ERRORING ============
genError :: String -> MLIRGen s a
genError msg = error $ msg ++ "\nEnvironment: \n" ++ showTab 1