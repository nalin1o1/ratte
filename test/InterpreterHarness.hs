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
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE InstanceSigs #-}

module InterpreterHarness where

import GenLib

import Polysemy
import Polysemy.Writer
import Polysemy.State
import Polysemy.Fail
import Control.Lens

data TestState t = MkTestState {
    _tOStream :: [String],
    _tSemTable :: ScopedTable ValueId t,
    _tFnTable :: Symbol -> [t] -> Sem (FunctionEffects String t (TestState t)) [t],
    _tBlkTable :: Symbol -> [t] -> Sem (BlockCallEffects String (TestState t)) [t]
}
makeLenses ''TestState

instance HasFunctionTable [t] (Sem (FunctionEffects String t (TestState t)) [t]) (TestState t) where
    sAddFunc :: Symbol -> ([t] -> Sem (FunctionEffects String t (TestState t)) [t]) -> TestState t -> TestState t
    sAddFunc sym fn ts =
        let prevFnTable = ts ^. tFnTable
            newFnTable str vs = if str == sym then fn vs else prevFnTable str vs
        in ts & tFnTable .~ newFnTable
    sCallFunc :: TestState t -> Symbol -> [t] -> Sem (FunctionEffects String t (TestState t)) [t]
    sCallFunc ts = ts ^. tFnTable

instance HasFunctionTable [t] (Sem (BlockCallEffects String (TestState t)) [t]) (TestState t) where
    sAddFunc :: Symbol -> ([t] -> Sem (BlockCallEffects String (TestState t)) [t]) -> TestState t -> TestState t
    sAddFunc sym fn ts =
        let prevBlkTable = ts ^. tBlkTable
            newBlkTable str vs = if str == sym then fn vs else prevBlkTable str vs
        in ts & tBlkTable .~ newBlkTable
    sCallFunc :: TestState t -> Symbol -> [t] -> Sem (BlockCallEffects String (TestState t)) [t]
    sCallFunc ts = ts ^. tBlkTable

instance ShowMLIR t => HasBlockCalls [t] (Sem (BlockCallEffects String (TestState t)) [t]) (TestState t) where
    sClearBlocks :: TestState t -> TestState t
    sClearBlocks ts = ts & tBlkTable .~ initTBlkTable

instance HasOStream (TestState t) where
    writeToStream :: String -> TestState t -> TestState t
    writeToStream str ts = ts & tOStream .~ ts ^. tOStream ++ [str]
    readStream :: TestState t -> [String]
    readStream ts = ts ^. tOStream

instance HasSemTable ValueId t (TestState t) where
    getSemStore :: TestState t -> ScopedTable ValueId t
    getSemStore = _tSemTable
    putSemStore :: ScopedTable ValueId t -> TestState t -> TestState t
    putSemStore st ts = ts & tSemTable .~ st
instance HasSem t (TestState t)

instance Scoping (TestState t) where
    sNewScope :: RegionType -> TestState t -> TestState t
    sNewScope rt ts = ts & tSemTable %~ tNewScope rt
    sCloseScope :: TestState t -> TestState t
    sCloseScope ts = ts & tSemTable %~ tCloseScope

initTFnTable :: (ShowMLIR t) => Symbol -> [t] -> Sem (FunctionEffects w t (TestState t)) [t]
initTFnTable fn vals = error ("unknown function: " ++ fn ++ ". called with argument: " ++ showMlirTuple vals)

initTBlkTable :: (ShowMLIR t) => Symbol -> [t] -> Sem (BlockCallEffects String (TestState t)) [t]
initTBlkTable fn vals = error ("unknown block: " ++ fn ++ ". called with argument: " ++ showMlirTuple vals)

initTestState :: (ShowMLIR t) => TestState t
initTestState = MkTestState {
    _tOStream = [],
    _tSemTable = emptyScopedTable,
    _tFnTable = initTFnTable,
    _tBlkTable = initTBlkTable
    }

--                                              errs    stdout   new state  ret value
execMain :: forall t. ShowMLIR t => TestState t -> Either String (String, (TestState t, [t]))
execMain ts = run . runFail . runWriter . runState ts . runBlockCall @t @(TestState t) $ runScope . runAssignment $ (ts ^. tFnTable) "main" []

runMain :: ShowMLIR t => TestState t -> String
runMain ts =
    case execMain ts of
        Left e -> error e
        Right (o, _) -> o

runMainWithError :: ShowMLIR t => TestState t -> Either String String
runMainWithError ts =
    case execMain ts of
        Left e -> Left e
        Right (o, _) -> Right o