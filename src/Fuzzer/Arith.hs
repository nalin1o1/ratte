{-# OPTIONS_GHC -Wno-orphans #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# HLINT ignore "Use newtype instead of data" #-}

module Fuzzer.Arith where

import Ast
import MLIRGen
import Dialect.Arith
import Dialect.Func
import Semantics.Capabilities

import Fuzzer.Printing
import Fuzzer.Utils

-- quickcheck tests

arbitraryArithOps :: (
    HasVarId s,
    HasTypeEnv s,
    HasFuncEnv s,
    HasFuncCallGraph s,
    Scoping s
    ) => [MLIRGen s MOperation]
arbitraryArithOps =
    let funcCallOp = genFuncCallOp
    in arithGens ++ replicate 2 funcCallOp

arbitraryArithInitOps :: (HasVarId s, HasTypeEnv s, Scoping s) => [MLIRGen s MOperation]
arbitraryArithInitOps = arithGens

arithSeed :: (HasVarId s, HasTypeEnv s) => MLIRGen s (Int, [MOperation])
arithSeed = do
    -- "seed" the block so variables are available for generation
    res <- sequence $ arithConstants ++ arithConstants
    return (length res, res)

genArithModule :: (
    HasVarId s,
    HasFuncId s,
    HasTypeEnv s,
    HasFuncCallGraph s,
    HasFuncEnv s,
    Scoping s
    ) => Int -> MLIRGen s MOperation
genArithModule = genModule (
    genAllFuncsWithMain
        (genOps arithSeed arbitraryArithInitOps) 0.1
        (genOps arithSeed arbitraryArithOps) 0.67 0.2 0.5 id
        (genOps noSeedOps arbitraryArithOps)
        genAllSnapshotOps)