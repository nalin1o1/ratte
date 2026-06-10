{-# OPTIONS_GHC -Wno-orphans #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE UndecidableSuperClasses #-}
{-# LANGUAGE FlexibleInstances #-}
{-# OPTIONS_GHC -Wall #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# HLINT ignore "Evaluate" #-}
{-# OPTIONS_GHC -Wno-orphans #-}

module Fuzzer.LinAlgGeneric where

import Ast
import MLIRGen
import Dialect.Func
import Dialect.General
import Dialect.OpDefn
import Dialect.Tensor
import Semantics.Capabilities

-- quickcheck tests
import Semantics.Interpreter
import Data.Sum
import AstPrinting

import Control.Monad.State.Lazy hiding (State)
import Semantics.GenContext
import Semantics.Embedding
import Semantics.Semantics
import Semantics.Capabilities.ConcreteTypeEnvSem
import Dialect.LinAlgGeneric
import Fuzzer.Printing
import Polysemy (Sem)
import Fuzzer.Utils

class (t ~ MLIRTypes ts,
    MLIRInt tInt, MLIRIndex tIndex, MLIRFloat tFloat, IndexCast tInt tIndex,
    MLIRScf tInt, MLIRIntBool tIndex tInt, Lattice t,
    MLIRTensor tInt tIntTensor, MLIRTensorConstant tIntTensor,
    '[Poison, tInt, tIndex, tFloat, tIntTensor] :<: ts,
    Eq t, ShowMLIR t, Scoping s, HasVarId s, HasTypeEnv s, HasUsageStatus s, HasConcreteTypeEnvSem tInt tIntTensor ts s,
    HasBlockCalls [t] (Sem (BlockCallEffects String s) [t]) s, HasOStream s, HasSem t s,
    HasFunctionTable [t] (Sem (FunctionEffects String t s) [t]) s, Printable t) 
    => LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s

linAlgInterpSem :: forall tInt tIndex tFloat tIntTensor t ts s. (
    LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s)
    => MOperation -> s -> Either String (String, s)
linAlgInterpSem = runMOpStateWriter linAlgInterpSem' embedLinAlgSem'
    where
        embedLinAlgSem' =
              toSem @(Tensor t) embedLinAlgSem'
            $ toSem @(Vector t) embedLinAlgSem'
            $ toSem @(LinAlg t) embedLinAlgSem'
            $ toSem @(Scf t) embedLinAlgSem'
            $ embedArith embedLinAlgSem'
            $ toSem @(DynFunc t) embedLinAlgSem'
            $ toSem @(Func t) embedLinAlgSem' unrecognizedOp
        linAlgInterpSem' =
              interpretFunc -- @t @(BaseEffects String t s) -- could not deduce: Member (FunctionTable [t] (Sem (FunctionEffects String t s) [t])) r
            . interpretDynFunc @tInt @tIntTensor
            . interpretArith @tInt @tIndex @tFloat
            . interpretScf @tInt
            . interpretLinAlg @tInt @tIntTensor
            . interpretVector
            . interpretDebug
            . interpretTensor @tInt @tIntTensor @tIndex

withLinAlgInterpSem :: forall tInt tIndex tFloat tIntTensor t ts s. (
    LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s)
    => MLIRGen s MOperation -> MLIRGen s MOperation
withLinAlgInterpSem = withWriterFailableSem @s @t (linAlgInterpSem @tInt @tIndex @tFloat @tIntTensor @t)

withLinAlgInterpSems :: forall tInt tIndex tFloat tIntTensor t ts s. (
    LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s)
    => MLIRGen s [MOperation] -> MLIRGen s [MOperation]
withLinAlgInterpSems = inSequence (withLinAlgInterpSem @tInt @tIndex @tFloat @tIntTensor @t)

withAllLinAlgSem :: forall tInt tIndex tFloat tIntTensor t ts s. (
    LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s)
    => MLIRGen s MOperation -> MLIRGen s MOperation
withAllLinAlgSem = withUsageSem . withConcreteTypeSem' @tInt @tIntTensor @ts . withLinAlgInterpSem @tInt @tIndex @tFloat @tIntTensor @t

withAllLinAlgSems :: forall tInt tIndex tFloat tIntTensor t ts s. (
    LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s)
    => MLIRGen s [MOperation] -> MLIRGen s [MOperation]
withAllLinAlgSems = inSequence (withAllLinAlgSem @tInt @tIndex @tFloat @tIntTensor @t)

-- ========================== defining fuzzer below ==========================
semTensorI64Constants :: forall tInt tIndex tFloat tIntTensor t ts s . (
    LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s
    ) => [Int] -> MLIRGen s [MOperation]
semTensorI64Constants = withAllLinAlgSems @tInt @tIndex @tFloat @tIntTensor @t . genTensorI64Constants

genSemLinAlgGenericSeed :: forall tInt tIndex tFloat tIntTensor t ts s . (
    LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s
    ) => MLIRGen s (Int, [MOperation])
genSemLinAlgGenericSeed = do
    sizes <- replicateM 5 $ frequencyM [
        (4, return 1),
        (2, return 2),
        (2, return 3)
        ]
    os <- semTensorI64Constants @tInt @tIndex @tFloat @tIntTensor @t sizes
    return (length os, os)

arbitraryLinAlgSemOps :: forall tInt tIndex tFloat tIntTensor t ts s . (
    LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s
    ) => [MLIRGen s MOperation]
arbitraryLinAlgSemOps = map (withAllLinAlgSem @tInt @tIndex @tFloat @tIntTensor @t) [
    genGeneric' @tInt @tIntTensor @ts @s 10 genericBodyGen,
    genCast @tInt @tIntTensor @ts
    ]
    where
        genericBodyGen = genGeom genericArithOps 5
        -- TODO: add other Arith ops here. These are just here as an example
        genericArithOps :: (HasVarId s, HasTypeEnv s) => [MLIRGen s MOperation]
        genericArithOps = standardGenerators $ MkDialectDesc "arith" $
            [singlyPolymorphic IntLike (2, 1) opName | opName <-
                ["addi", "andi", "maxsi", "maxui", "minsi", "minui", "muli",
                "ori", "subi", "xori"]]-- ++
            -- [ "addui_extended" <-: [0#FixedWidthIntLike, 0#FixedWidthIntLike] ~> [0#FixedWidthIntLike, t "i1"]
            -- , "mulsi_extended" <-: [0#FixedWidthIntLike, 0#FixedWidthIntLike] ~> [0#FixedWidthIntLike, 0#FixedWidthIntLike]
            -- , "mului_extended" <-: [0#IntLike, 0#IntLike] ~> [0#IntLike, 0#IntLike]
            -- , "extsi" <-: [0 # FixedWidthIntLike .& WidthLt (c 64)] ~> [1 # FixedWidthIntLike .& WidthGt (WidthOf 0)]
            -- , "extui" <-: [0 # FixedWidthIntLike .& WidthLt (c 64)] ~> [1 # FixedWidthIntLike .& WidthGt (WidthOf 0)]
            -- , "trunci" <-: [0 # FixedWidthIntLike .& WidthGt (c 1)] ~> [1 # FixedWidthIntLike .& WidthLt (WidthOf 0)]
            -- , "select" <-: [t "i1", 0#Any, 0#Any] ~> [0#Any]
            -- , "index_cast" <-: [0 # FixedWidthIntLike .| Is (MkT "index")] ~> [1 # XorWith 0 FixedWidthIntLike (Is (MkT "index"))]
            -- , "index_castui" <-: [0 # FixedWidthIntLike .| Is (MkT "index")] ~> [1 # XorWith 0 FixedWidthIntLike (Is (MkT "index"))]
            -- ]


genGenericTensorMainFn :: forall tInt tIndex tFloat tIntTensor t ts s . (
    LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s
    ) => Int -> MLIRGen s MOperation
genGenericTensorMainFn n = genFuncFuncOp (
        fuzzerMainBody
            (genSemLinAlgGenericSeed @tInt @tIndex @tFloat @tIntTensor @t)
            (arbitraryLinAlgSemOps @tInt @tIndex @tFloat @tIntTensor @t)
            (usageSnapshot [WellDefined] (
                \vid vty -> withAllLinAlgSem @tInt @tIndex @tFloat @tIntTensor @t (makeDefinedSnapshot @tInt @tInt @tIntTensor @t vid vty)
                ))
            -- withAllLinAlgSems @tInt @tFloat @tIntTensor @t (genAllUsedDefinedSnapshotOps @tInt @tInt @tIntTensor @t [WellDefined]))
            n
    ) "main" (MkFuncType [] [])

genLinAlgGenericAllFns :: forall tInt tIndex tFloat tIntTensor t ts s . (
    LinAlgSemRequirements tInt tIndex tFloat tIntTensor t ts s
    ) => Int -> MLIRGen s (MOperation, [MOperation])
genLinAlgGenericAllFns n = do
    printFns <- withAllLinAlgSems @tInt @tIndex @tFloat @tIntTensor @t $ tensorPrintFns
    mainFn <- genGenericTensorMainFn @tInt @tIndex @tFloat @tIntTensor @t n
    return (mainFn, printFns)

type LinAlgGenericTypes = '[IntImpl, IndexImpl, FloatImpl, TensorImpl IntImpl, Poison]
type LinAlgGenericValue = MLIRTypes LinAlgGenericTypes
instance HasConcreteTypeEnvSem IntImpl (TensorImpl IntImpl) LinAlgGenericTypes (GenContext LinAlgGenericValue)
instance LinAlgSemRequirements IntImpl IndexImpl FloatImpl (TensorImpl IntImpl) LinAlgGenericValue LinAlgGenericTypes (GenContext LinAlgGenericValue)

genLinAlgGenericModule :: Int -> MLIRGen (GenContext LinAlgGenericValue) MOperation
genLinAlgGenericModule = genModule (genLinAlgGenericAllFns @IntImpl @IndexImpl @FloatImpl @(TensorImpl IntImpl) @LinAlgGenericValue)