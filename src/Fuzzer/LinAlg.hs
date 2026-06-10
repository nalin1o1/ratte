{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# HLINT ignore "Use newtype instead of data" #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}

module Fuzzer.LinAlg where

import Ast
import MLIRGen
import Dialect.LinAlg
import Dialect.Func
import Semantics.Capabilities
import Fuzzer.Printing

-- quickcheck tests
import Dialect.Tensor
import Control.Monad
import Fuzzer.Utils

genLargeTensorI64Constants :: (HasVarId s, HasTypeEnv s) => MLIRGen s [MOperation]
genLargeTensorI64Constants = do
    lows <- replicateM 3 $ chooseIntM (1, 4)
    his <- replicateM 2 $ chooseIntM (5, 8)
    -- choose some numbers to form the dimensions
    -- choose this way such that the max tensor that can be generated has size
    -- 4x4x4x8x8 = 4096
    -- total lists: 5 + 20 + 60 + 120 + 120 = 325
    -- upper bound on elems generated: 4096 * 325 = 1,328,000
    -- which would still (barely) be manageable
    -- average tensor size:
    --  E(Size) = E(L^3 * H^2) = E(L)^3 * E(H)^2 by independence
    --  => E(Size) = (2.5)^3 * (6.5)^2 = 244.14
    -- 5! / 4! = 5 lists
    -- 5! / 3! = 20 lists
    -- 5! / 2! = 60 lists
    -- 5! / 1! = 120 lists
    -- 5! / 0! = 120 lists
    genTensorI64Constants $ lows ++ his

genLinAlgLargeSeed :: (HasVarId s, HasTypeEnv s) => MLIRGen s (Int, [MOperation])
genLinAlgLargeSeed = do
    os <- genLargeTensorI64Constants
    return (length os, os)

genLinAlgMainFn :: (HasVarId s, HasTypeEnv s, Scoping s) => Int -> MLIRGen s MOperation
genLinAlgMainFn n = genFuncFuncOp (fuzzerMainBody genLinAlgLargeSeed linAlgGens genAllSnapshotOps n) "main" (MkFuncType [] [])

genLinAlgAllFns :: (HasVarId s, HasTypeEnv s, Scoping s) => Int -> MLIRGen s (MOperation, [MOperation])
genLinAlgAllFns n = do
    printFns <- tensorPrintFns
    mainFn <- genLinAlgMainFn n
    return (mainFn, printFns)

genLinAlgModule :: (HasVarId s, Scoping s, HasTypeEnv s) => Int -> MLIRGen s MOperation
genLinAlgModule = genModule genLinAlgAllFns