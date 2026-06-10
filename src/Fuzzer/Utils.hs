{-# OPTIONS_GHC -Wno-orphans #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# HLINT ignore "Use newtype instead of data" #-}

module Fuzzer.Utils where

import Ast
import MLIRGen
import Dialect.General
import Dialect.Func
import Semantics.Capabilities
import Semantics.Embedding.InterpEffects


seedOps :: [MLIRGen s MOperation] -> MLIRGen s (Int, [MOperation])
seedOps constants = do
    os <- sequence constants
    return (length os, os)

noSeedOps :: MLIRGen s (Int, [MOperation])
noSeedOps = return (0, [])

fuzzerMainBody :: MLIRGen s (Int, [MOperation]) -> [MLIRGen s MOperation] -> MLIRGen s [MOperation] -> Int -> MLIRGen s [MOperation]
fuzzerMainBody genSeed bodyOps genOracleOps n = do
    (_, seeds) <- genSeed
    os <- genGeom bodyOps n
    oracles <- genOracleOps
    return $ seeds ++ os ++ oracles

genOps :: MLIRGen s (Int, [MOperation]) -> [MLIRGen s MOperation] -> Int -> MLIRGen s [MOperation]
genOps seedGen opsGen n = do
    (nseed, vseed) <- seedGen
    vss <- genGeom opsGen (n-nseed)
    return $ vseed ++ vss

-- generate initial parts of the main function
-- generate the other functions based on the main functions initially generated stuff
-- generate the rest of the main function
genAllFuncsWithMain ::
    (HasVarId s, HasFuncId s, HasTypeEnv s, HasFuncEnv s, Scoping s)
    => (Int -> MLIRGen s [MOperation]) -> Double
    -> (Int -> MLIRGen s [MOperation]) -> Double -> Double -> Double -> (MLIRGen s MOperation -> MLIRGen s MOperation)
    -> (Int -> MLIRGen s [MOperation])
    -> MLIRGen s [MOperation]
    -> Int -> MLIRGen s (MOperation, [MOperation])
genAllFuncsWithMain initMainGen pfInit fnBodyGen pfFn pfFnMin pfFnMax fnSem restMainGen snapshotGen n =
    let mainFuncType = MkFuncType [] []
        pInit = round $ fromIntegral n * pfInit
        pFunc = round $ fromIntegral (n - pInit) * pfFn
        minFuncSize = round $ fromIntegral pFunc * pfFnMin
        maxFuncSize = round $ fromIntegral pFunc * pfFnMax
        pRest = n - pInit - pFunc
    in do
        mainInit <- initMainGen pInit
        funcs <- genFuncs fnSem pFunc (minFuncSize, maxFuncSize) fnBodyGen
        mainRest <- restMainGen pRest
        snapshots <- snapshotGen
        return (cstrMainFuncFuncOp mainFuncType "main" (mainInit ++ mainRest ++ snapshots), funcs)
        -- (, funcs) <$> genFuncFuncOp (return mainInit <++> restMainGen pRest <++> snapshotGen) "main" mainFuncType

genModule :: (HasVarId s, Scoping s, HasTypeEnv s) 
    => (Int -> MLIRGen s (MOperation, [MOperation])) -> Int -> MLIRGen s MOperation
genModule gen n = do
    -- generate all functions
    (mainFn, otherFns) <- gen (n-1)
    Single <$> operation "builtin.module" [] [] ([]-->[]) [
        region Standard [block "bb0" [] (return $ otherFns ++ [mainFn])]
        ]