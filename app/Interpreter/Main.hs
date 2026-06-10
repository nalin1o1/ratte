{-# OPTIONS_GHC -Wno-orphans #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE DataKinds #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE PolyKinds #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE TypeOperators #-}
{-# LANGUAGE TypeFamilies #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE DeriveDataTypeable #-}
{-# LANGUAGE RecordWildCards  #-}

module Main where

import GenLib hiding (name, interpSem)

import Control.Lens
import Polysemy hiding (interpret)
import Polysemy.Fail
import Polysemy.Writer
import Polysemy.State

import Data.Sum

import System.Console.CmdArgs

type EntryPoint = String
type MLIROutput = String
data InterpArgs = MkInterpArgs {
    fileName :: String,
    mainFn :: EntryPoint
    } deriving (Show, Data, Typeable)

-- setting up environment for the interpreter to execute
data InterpState t = MkInterpState {
    _tOStream :: [String],
    _tSemTable :: ScopedTable ValueId t,
    _tFnTable :: Symbol -> [t] -> Sem (FunctionEffects String t (InterpState t)) [t],
    _tBlkTable :: Symbol -> [t] -> Sem (BlockCallEffects String (InterpState t)) [t]
}
makeLenses ''InterpState

instance HasFunctionTable [t] (Sem (FunctionEffects String t (InterpState t)) [t]) (InterpState t) where
    sAddFunc :: Symbol -> ([t] -> Sem (FunctionEffects String t (InterpState t)) [t]) -> InterpState t -> InterpState t
    sAddFunc sym fn ts =
        let prevFnTable = ts ^. tFnTable
            newFnTable str vs = if str == sym then fn vs else prevFnTable str vs
        in ts & tFnTable .~ newFnTable
    sCallFunc :: InterpState t -> Symbol -> [t] -> Sem (FunctionEffects String t (InterpState t)) [t]
    sCallFunc ts = ts ^. tFnTable

instance HasFunctionTable [t] (Sem (BlockCallEffects String (InterpState t)) [t]) (InterpState t) where
    sAddFunc :: Symbol -> ([t] -> Sem (BlockCallEffects String (InterpState t)) [t]) -> InterpState t -> InterpState t
    sAddFunc sym blk ts =
        let prevBlkTable = ts ^. tBlkTable
            newBlkTable str vs = if str == sym then blk vs else prevBlkTable str vs
        in ts & tBlkTable .~ newBlkTable
    sCallFunc :: InterpState t -> Symbol -> [t] -> Sem (BlockCallEffects String (InterpState t)) [t]
    sCallFunc ts = ts ^. tBlkTable

instance ShowMLIR t => HasBlockCalls [t] (Sem (BlockCallEffects String (InterpState t)) [t]) (InterpState t) where
    sClearBlocks :: InterpState t -> InterpState t
    sClearBlocks ts = ts & tBlkTable .~ initTBlkTable

instance HasOStream (InterpState t) where
    writeToStream :: String -> InterpState t -> InterpState t
    writeToStream str ts = ts & tOStream .~ ts ^. tOStream ++ [str]
    readStream :: InterpState t -> [String]
    readStream ts = ts ^. tOStream

instance HasSemTable ValueId t (InterpState t) where
    getSemStore :: InterpState t -> ScopedTable ValueId t
    getSemStore = _tSemTable
    putSemStore :: ScopedTable ValueId t -> InterpState t -> InterpState t
    putSemStore st ts = ts & tSemTable .~ st
instance HasSem t (InterpState t)

instance Scoping (InterpState t) where
    sNewScope :: RegionType -> InterpState t -> InterpState t
    sNewScope rt ts = ts & tSemTable %~ tNewScope rt
    sCloseScope :: InterpState t -> InterpState t
    sCloseScope ts = ts & tSemTable %~ tCloseScope

initTFnTable :: (ShowMLIR t) => Symbol -> [t] -> Sem (FunctionEffects w t (InterpState t)) [t]
initTFnTable fn vals = error ("unknown function: " ++ fn ++ ". called with argument: " ++ showMlirTuple vals)

initTBlkTable :: (ShowMLIR t) => Symbol -> [t] -> Sem (BlockCallEffects String (InterpState t)) [t]
initTBlkTable blk vals = error ("unknown block: " ++ blk ++ ". called with argument: " ++ showMlirTuple vals)

initInterpState :: (ShowMLIR t) => InterpState t
initInterpState = MkInterpState {
    _tOStream = [],
    _tSemTable = emptyScopedTable,
    _tFnTable = initTFnTable,
    _tBlkTable = initTBlkTable
    }

--                                   errs    stdout   new state  ret value
execFn :: forall t. ShowMLIR t => String -> InterpState t -> Either String (String, (InterpState t, [t]))
execFn fn ts =
      run
    . runFail
    . runWriter
    . runState ts
    . runBlockCall @t @(InterpState t)
    . runScope
    . runAssignment $ (ts ^. tFnTable) fn []

runFn :: ShowMLIR t => String -> InterpState t -> String
runFn fn ts =
    case execFn fn ts of
        Left e -> error e
        Right (o, _) -> o

runFnWithError :: ShowMLIR t => String -> InterpState t -> Either String String
runFnWithError fn ts =
    case execFn fn ts of
        Left e -> Left e
        Right (o, _) -> Right o

interpreterArgs :: Mode (CmdArgs InterpArgs)
interpreterArgs = cmdArgsMode $ MkInterpArgs {
    fileName = "prog.mlir" &= help "MLIR file to interpret",
    mainFn = "main" &= help "Name of the main (entry point) function"
    }
    &= summary "ref-interpreters: quickchecked reference interpreters for MLIR"

type InterpValue = MLIRTypes '[IntImpl, IndexImpl, FloatImpl, TensorImpl IntImpl, Poison]

computeSem :: forall tInt tIndex tFloat tIntTensor t ts s . (
    t ~ MLIRTypes ts,
    MLIRInt tInt, MLIRIndex tIndex, IndexCast tInt tIndex, MLIRFloat tFloat, MLIRIntBool tIndex tInt,
    MLIRTensor tInt tIntTensor,
    MLIRScf tInt, Lattice t,
    MLIRTensorConstant tIntTensor, 
    '[Poison, tInt, tIndex, tFloat, tIntTensor] :<: ts, Poisonable t,
    Scoping s, ShowMLIR t,
    Printable t, HasOStream s, HasSem t s, 
    HasBlockCalls [t] (Sem (BlockCallEffects String s) [t]) s,
    HasFunctionTable [t] (Sem (FunctionEffects String t s) [t]) s)
    => MOperation -> s -> SemOutput s
computeSem mop s' = SemOutput (runMOpStateWriter @String @t @s interpSem' embedSem' mop s')
    where
        interpSem' =
              interpretFunc
            . interpretDynFunc @tInt @tIntTensor
            . interpretArith @tInt @tIndex @tFloat
            . interpretScf @tInt
            . interpretVector
            . interpretDebug
            . interpretLinAlg @tInt @tIntTensor
            . interpretTensor @tInt @tIntTensor @tIndex
        embedSem' =
              toSem @(Debug t) embedSem'
            $ toSem @(Tensor t) embedSem'
            $ toSem @(LinAlg t) embedSem'
            $ toSem @(Vector t) embedSem'
            $ toSem @(Scf t) embedSem'
            $ embedArith embedSem'
            $ toSem @(DynFunc t) embedSem'
            $ toSem @(Func t) embedSem' unrecognizedOp

runSem :: MOperation -> InterpState InterpValue -> SemOutput (InterpState InterpValue)
runSem = computeSem @IntImpl @IndexImpl @FloatImpl @(TensorImpl IntImpl) @InterpValue

initState :: InterpState InterpValue
initState = initInterpState @InterpValue

interpret :: EntryPoint -> Operation -> MLIROutput
interpret entry o =
    let fnMOps = map Single $ moduleFunctions o
        fnSems = map runSem fnMOps
        interpAllFuncs = foldr (=<<) (return initState) fnSems
    in runFn entry $ getState interpAllFuncs

-- break down operation into function calls
moduleFunctions :: Operation -> [Operation]
moduleFunctions (MkOp _ "module" _ _ [moduleBody] _ _) = getFirstBlockOps moduleBody
moduleFunctions (MkOp _ "builtin.module" _ _ [moduleBody] _ _) = getFirstBlockOps moduleBody
moduleFunctions _ = error "expected module op"

main :: IO ()
main = do
    MkInterpArgs {..} <- cmdArgsRun interpreterArgs
    res <- interpret mainFn . parseOp <$> readFile fileName
    putStrLn res