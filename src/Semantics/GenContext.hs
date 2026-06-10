{-# OPTIONS_GHC -Wall #-}
{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE RecordWildCards #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE NamedFieldPuns #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE GeneralizedNewtypeDeriving #-}
{-# LANGUAGE InstanceSigs #-}

module Semantics.GenContext where

import Ast
import AstPrinting
import Semantics.Capabilities
import Semantics.ScopedTable
import Semantics.Embedding.InterpEffects.Scope

import Data.Set

import Control.Lens hiding (matching, elements, from, to)
import Polysemy
import Semantics.Embedding.Base
import Polysemy.Fail

data IdTable = MkIdTable { _ival :: VarId, _ifunc :: FuncId, _iblock :: BlockId }
makeLenses ''IdTable

type InterpSem t = ScopedTable ValueId t

data GenContext t = MkGenContext {
    _typeEnv :: TypeEnv,
    _funcEnv :: FuncEnv,
    _funcCallGraph :: FuncCallGraph,
    _idTable :: IdTable,
    _interpSem :: ScopedTable ValueId t,
    _usageStatus :: UsageStatus,
    _concreteTypes :: ConcreteTypeEnv,
    _outputStream :: [String],
    _funcTable :: Symbol -> [t] -> Sem (FunctionEffects String t (GenContext t)) [t],
    _blockTable :: Symbol -> [t] -> Sem (BlockCallEffects String (GenContext t)) [t]}
makeLenses ''GenContext

instance HasFreshId VarId (GenContext t) where
    getFreshId :: GenContext t -> (GenContext t, VarId)
    getFreshId ctx = let currVal = ctx ^. idTable . ival
        in (ctx & (idTable . ival) .~ succ currVal, currVal)
instance HasVarId (GenContext t)

instance HasFreshId FuncId (GenContext t) where
    getFreshId :: GenContext t -> (GenContext t, FuncId)
    getFreshId ctx = let currVal = ctx ^. idTable . ifunc
        in (ctx & (idTable . ifunc) .~ succ currVal, currVal)
instance HasFuncId (GenContext t)

instance HasFreshId BlockId (GenContext t) where
    getFreshId :: GenContext t -> (GenContext t, BlockId)
    getFreshId ctx = let currVal = ctx ^. idTable . iblock
        in (ctx & (idTable . iblock) .~ succ currVal, currVal)
instance HasBlockId (GenContext t)

instance HasSemTable ValueId Type (GenContext t) where
    getSemStore :: GenContext t -> TypeEnv
    getSemStore = view typeEnv
    putSemStore :: TypeEnv -> GenContext t -> GenContext t
    putSemStore = set typeEnv
instance HasTypeEnv (GenContext t)

instance HasSemTable Symbol Type (GenContext t) where
    getSemStore :: GenContext t -> FuncEnv
    getSemStore = view funcEnv
    putSemStore :: FuncEnv -> GenContext t -> GenContext t
    putSemStore = set funcEnv
instance HasFuncEnv (GenContext t)

instance HasSemTable Symbol (Set Symbol) (GenContext t) where
    getSemStore :: GenContext t -> FuncCallGraph
    getSemStore = view funcCallGraph
    putSemStore :: FuncCallGraph -> GenContext t -> GenContext t
    putSemStore = set funcCallGraph
instance HasFuncCallGraph (GenContext t)

instance HasSemTable ValueId t (GenContext t) where
    getSemStore :: GenContext t -> InterpSem t
    getSemStore = view interpSem
    putSemStore :: InterpSem t -> GenContext t -> GenContext t
    putSemStore = set interpSem
instance HasSem t (GenContext t)

instance HasSemTable ValueId Usage (GenContext t) where
    getSemStore :: GenContext t -> UsageStatus
    getSemStore = view usageStatus
    putSemStore :: UsageStatus -> GenContext t -> GenContext t
    putSemStore = set usageStatus
instance HasUsageStatus (GenContext t)

instance HasSemTable ValueId ConcreteType (GenContext t) where
    getSemStore :: GenContext t -> ConcreteTypeEnv
    getSemStore = view concreteTypes
    putSemStore :: ConcreteTypeEnv -> GenContext t -> GenContext t
    putSemStore = set concreteTypes
instance HasConcreteTypeEnv (GenContext t)

instance Scoping (GenContext t) where
    sNewScope :: RegionType -> GenContext t -> GenContext t
    sNewScope rty ctx =
        let newTEnv :: TypeEnv = tNewScope rty $ getSemStore ctx
            newInterpSem :: InterpSem t = tNewScope rty $ getSemStore ctx
            newUsageStatus :: UsageStatus = tNewScope rty $ getSemStore ctx
            newConcreteTypes :: ConcreteTypeEnv = tNewScope rty $ getSemStore ctx
        in   putSemStore newTEnv
           . putSemStore newUsageStatus
           . putSemStore newInterpSem
           . putSemStore newConcreteTypes $ ctx
    sCloseScope :: GenContext t -> GenContext t
    sCloseScope ctx =
        let newTEnv :: TypeEnv = tCloseScope $ getSemStore ctx
            newInterpSem :: InterpSem t = tCloseScope $ getSemStore ctx
            newUsageStatus :: UsageStatus = tCloseScope $ getSemStore ctx
            newConcreteTypes :: ConcreteTypeEnv = tCloseScope $ getSemStore ctx
        in   putSemStore newTEnv
           . putSemStore newUsageStatus
           . putSemStore newInterpSem
           . putSemStore newConcreteTypes $ ctx

instance HasOStream (GenContext t) where
    writeToStream :: String -> GenContext t -> GenContext t
    writeToStream s ctx = ctx & outputStream %~ (++[s])
    readStream :: GenContext t -> [String]
    readStream = view outputStream

instance ShowMLIR t => HasFunctionTable [t] (Sem (FunctionEffects String t (GenContext t)) [t]) (GenContext t) where
    sAddFunc :: Symbol -> ([t] -> Sem (FunctionEffects String t (GenContext t)) [t]) -> GenContext t -> GenContext t
    sAddFunc sym f ctx =
        let prevFnTable = ctx ^. funcTable
            newFnTable s vs = if s == sym then f vs else prevFnTable s vs
        in ctx & funcTable .~ newFnTable
    sCallFunc :: GenContext t -> Symbol -> [t] -> Sem (FunctionEffects String t (GenContext t)) [t]
    sCallFunc ctx = ctx ^. funcTable

instance ShowMLIR t => HasFunctionTable [t] (Sem (BlockCallEffects String (GenContext t)) [t]) (GenContext t) where
    sAddFunc :: Symbol -> ([t] -> Sem (BlockCallEffects String (GenContext t)) [t]) -> GenContext t -> GenContext t
    sAddFunc sym f ctx =
        let prevBlockTable = ctx ^. blockTable
            newBlockTable s vs = if s == sym then f vs else prevBlockTable s vs
        in ctx & blockTable .~ newBlockTable
    sCallFunc :: GenContext t -> Symbol -> [t] -> Sem (BlockCallEffects String (GenContext t)) [t]
    sCallFunc ctx = ctx ^. blockTable

instance ShowMLIR t => HasBlockCalls [t] (Sem (BlockCallEffects String (GenContext t)) [t]) (GenContext t) where
    sClearBlocks :: GenContext t -> GenContext t
    sClearBlocks ctx = ctx & blockTable .~ initBlockTable

-- type/symbol environments can include some initial builtins
initIdTable :: IdTable
initIdTable = MkIdTable {_ival=VId 0, _ifunc=FId 0, _iblock=BId 0}

-- TODO: error here: print out some messages from GenContext
initFuncTable :: (ShowMLIR t, Members '[Fail] r) => Symbol -> [t] -> Sem r [t]
initFuncTable fn vals = fail ("unknown function: " ++ fn ++ ". called with argument: " ++ showMlirTuple vals)

initBlockTable :: (ShowMLIR t, Members '[Fail] r) => Symbol -> [t] -> Sem r [t]
initBlockTable bn vals = fail ("unknown block: " ++ bn ++ ". called with argument: " ++ showMlirTuple vals)

initGenContext :: ShowMLIR t => GenContext t
initGenContext = MkGenContext {
    _typeEnv=emptyScopedTable,
    _funcEnv=emptyScopedTable,
    _funcCallGraph=emptyScopedTable,
    _idTable=initIdTable,
    _interpSem=emptyScopedTable,
    _usageStatus=emptyScopedTable,
    _concreteTypes=emptyScopedTable,
    _outputStream=[],
    _funcTable=initFuncTable,
    _blockTable=initBlockTable
    }