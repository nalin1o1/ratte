{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE TypeApplications #-}
{-# HLINT ignore "Use newtype instead of data" #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE UndecidableSuperClasses #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# HLINT ignore "Evaluate" #-}

module Fuzzer.Tensor where

import Ast
import MLIRGen
import Dialect.Arith
import Dialect.Func
import Dialect.General
import Semantics.Capabilities
import Semantics.Capabilities.ConcreteTypeEnvSem

-- quickcheck tests
import Control.Monad
import Dialect.Tensor
import Data.Sum
import Semantics.Semantics
import Semantics.Embedding
import Semantics.Interpreter
import AstPrinting
import Semantics.GenContext
import Dialect.OpDefn
import Dialect.Builtin

import Fuzzer.Printing
import Polysemy (Sem)
import Fuzzer.Utils

class (t ~ MLIRTypes ts,
    MLIRInt tInt, MLIRIndex tIndex, MLIRFloat tFloat, IndexCast tInt tIndex,
    MLIRScf tInt, MLIRIntBool tIndex tInt, Lattice t,
    MLIRTensor tInt tIntTensor, MLIRTensorConstant tIntTensor,
    '[Poison, tIntTensor, tInt, tIndex, tFloat] :<: ts, Eq t,
    HasBlockCalls [t] (Sem (BlockCallEffects String s) [t]) s,
    ShowMLIR t, Scoping s, HasVarId s, HasTypeEnv s, HasUsageStatus s, HasConcreteTypeEnvSem tInt tIntTensor ts s, HasSem t s,
    HasFunctionTable [t] (Sem (FunctionEffects String t s) [t]) s, Printable t, HasOStream s
    ) => TensorSemRequirements tInt tIndex tFloat tIntTensor t ts s

-- Tensor interpretation semantics
tensorInterpSem :: forall tInt tIndex tFloat tIntTensor t ts s. (
    TensorSemRequirements tInt tIndex tFloat tIntTensor t ts s)
    => MOperation -> s -> Either String (String, s)
tensorInterpSem = runMOpStateWriter tensorInterpSem' embedTensorSem'
    where
        tensorInterpSem' = -- Sem r a -> Sem BaseEffects a
              interpretFunc -- @t @(BaseEffects String t s)
            . interpretDynFunc @tInt @tIntTensor 
            . interpretArith @tInt @tIndex @tFloat
            . interpretScf @tInt
            . interpretVector
            . interpretDebug
            . interpretTensor @tInt @tIntTensor @tIndex
        embedTensorSem' = -- Operation -> Sem r a
              toSem @(Tensor t) embedTensorSem'
            $ toSem @(Vector t) embedTensorSem'
            $ toSem @(Scf t) embedTensorSem'
            $ embedArith embedTensorSem'
            $ toSem @(DynFunc t) embedTensorSem'
            $ toSem @(Func t) embedTensorSem' unrecognizedOp

withTensorInterpSem :: forall tInt tIndex tFloat tIntTensor t ts s. (
    TensorSemRequirements tInt tIndex tFloat tIntTensor t ts s)
    => MLIRGen s MOperation -> MLIRGen s MOperation
withTensorInterpSem = withWriterFailableSem @s @t (tensorInterpSem @tInt @tIndex @tFloat @tIntTensor @t)

-- all semantics
withAllTensorSem :: forall tInt tIndex tFloat tIntTensor t ts s. (
    TensorSemRequirements tInt tIndex tFloat tIntTensor t ts s)
    => MLIRGen s MOperation -> MLIRGen s MOperation
withAllTensorSem = withUsageSem . withConcreteTypeSem' @tInt @tIntTensor @ts . withTensorInterpSem @tInt @tIndex @tFloat @tIntTensor @t

withAllTensorSems :: forall tInt tIndex tFloat tIntTensor t ts s. (
    TensorSemRequirements tInt tIndex tFloat tIntTensor t ts s)
    => MLIRGen s [MOperation] -> MLIRGen s [MOperation]
withAllTensorSems = inSequence (withAllTensorSem @tInt @tIndex @tFloat @tIntTensor @t)

-- ========================== defining fuzzer below ==========================
semArithConstants :: forall tInt tIndex tFloat tIntTensor t ts s. (
    TensorSemRequirements tInt tIndex tFloat tIntTensor t ts s
    ) => [MLIRGen s MOperation]
semArithConstants = map (withAllTensorSem @tInt @tIndex @tFloat @tIntTensor @t) arithConstants

semTensorSeedOps :: forall tInt tIndex tFloat tIntTensor t ts s. (
    TensorSemRequirements tInt tIndex tFloat tIntTensor t ts s
    ) => MLIRGen s (Int, [MOperation])
semTensorSeedOps = do
    sizes <- replicateM 5 $ frequencyM [
        (4, return 1),
        (2, return 2),
        (2, return 3)
        ]
    os <- withAllTensorSems @tInt @tIndex @tFloat @tIntTensor @t $ genTensorI64Constants sizes
    return (length os, os)

arbitraryTensorSemOps :: forall tInt tIndex tFloat tIntTensor t ts s . (
    TensorSemRequirements tInt tIndex tFloat tIntTensor t ts s
    ) => [MLIRGen s MOperation]
arbitraryTensorSemOps = map (withAllTensorSem @tInt @tIndex @tFloat @tIntTensor @t) [
      genCast @tInt @tIntTensor @ts
    , genExtract @tInt @tIntTensor @t @ts
    , genGenerate @tInt @tIntTensor @ts I64 (genGeom tensorGenerateArithOps 10)
    -- , genGenerate @tInt @tIntTensor @ts Index (genGeom tensorGenerateArithOps 10)
    ]
    where
        tensorGenerateArithOps :: (HasVarId s, HasTypeEnv s) => [MLIRGen s MOperation]
        tensorGenerateArithOps =
            [genArithConstantI 64, genArithConstantIndex] ++
             standardGenerators (MkDialectDesc "arith" $
                [ singlyPolymorphic IntLike (2, 1) opName | opName <-
                    ["addi", "andi", "maxsi", "maxui", "minsi", "minui", "muli",
                    "ori", "subi", "xori"]] ++
                [ "index_cast" <-: [0 # FixedWidthIntLike .| Is (MkT "index")] ~> [1 # XorWith 0 FixedWidthIntLike (Is (MkT "index"))]
                , "index_castui" <-: [0 # FixedWidthIntLike .| Is (MkT "index")] ~> [1 # XorWith 0 FixedWidthIntLike (Is (MkT "index"))]])

genTensorMainFn :: forall tInt tIndex tFloat tIntTensor t ts s . (
    TensorSemRequirements tInt tIndex tFloat tIntTensor t ts s
    ) => Int -> MLIRGen s MOperation
genTensorMainFn n = genFuncFuncOp (
        fuzzerMainBody
            (semTensorSeedOps @tInt @tIndex @tFloat @tIntTensor @t)
            (arbitraryTensorSemOps @tInt @tIndex @tFloat @tIntTensor @t)
            (withAllTensorSems @tInt @tIndex @tFloat @tIntTensor @t $ genAllUsageSnapshotOps [WellDefined])
            n
    ) "main" (MkFuncType [] [])

genTensorAllFns :: forall tInt tIndex tFloat tIntTensor t ts s . (
    TensorSemRequirements tInt tIndex tFloat tIntTensor t ts s
    ) => Int -> MLIRGen s (MOperation, [MOperation])
genTensorAllFns n = do
    printFns <- withAllTensorSems @tInt @tIndex @tFloat @tIntTensor @t $ tensorPrintFns
    mainFn <- genTensorMainFn @tInt @tIndex @tFloat @tIntTensor @t n
    return (mainFn, printFns)

type TensorTypes = '[IntImpl, IndexImpl, FloatImpl, TensorImpl IntImpl, Poison]
type TensorValue = MLIRTypes TensorTypes
instance HasConcreteTypeEnvSem IntImpl (TensorImpl IntImpl) TensorTypes (GenContext TensorValue)
instance TensorSemRequirements IntImpl IndexImpl FloatImpl (TensorImpl IntImpl) TensorValue TensorTypes (GenContext TensorValue)

genTensorModule :: Int -> MLIRGen (GenContext TensorValue) MOperation
genTensorModule = genModule (genTensorAllFns @IntImpl @IndexImpl @FloatImpl @(TensorImpl IntImpl) @TensorValue)