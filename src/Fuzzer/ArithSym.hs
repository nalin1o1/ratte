{-# OPTIONS_GHC -Wno-orphans #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE TypeApplications #-}
{-# HLINT ignore "Redundant bracket" #-}
{-# LANGUAGE AllowAmbiguousTypes #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE UndecidableSuperClasses #-}

module Fuzzer.ArithSym where

import Ast
import AstPrinting
import MLIRGen
import Constraint
import Dialect.Func
import Dialect.General
import Dialect.Arith
import Dialect.OpDefn
import Dialect.Scf

import Semantics.Capabilities
import Semantics.Interpreter

import Fuzzer.Printing
import Fuzzer.Utils

import qualified Data.Set as Set
import Data.Sum
import Semantics.Embedding
import Semantics.Semantics
import Constants
import Semantics.GenContext
import Polysemy (Sem)

-- to do here: 
-- generate functions and treat the arguments as symbolic
-- semantics to save constraints on the function arguments, alongside the function tables
-- just generate a few functions, and call them

class (t ~ MLIRTypes ts,
    MLIRInt tInt, MLIRFloat tFloat, MLIRIndex tIndex, IndexCast tInt tIndex,
    MLIRScf tInt, MLIRIntBool tIndex tInt, Lattice t,
    '[tInt, tIndex, tFloat] :<: ts, Poisonable t,
    HasFunctionTable [t] (Sem (FunctionEffects String t s) [t]) s,
    Scoping s, ShowMLIR t, HasBlockCalls [t] (Sem (BlockCallEffects String s) [t]) s,
    Printable t, HasOStream s, HasSem t s,
    HasFuncEnv s, HasTypeEnv s, HasVarId s, Scoping s,
    HasFuncId s, HasSemTable Symbol (Set.Set Symbol) s)
    => ArithSemRequirements tInt tIndex tFloat t ts s

basicArithDescs :: DialectDesc
basicArithDescs = MkDialectDesc "arith" $
    [singlyPolymorphic IntLike (2, 1) opName | opName <-
        ["addi", "subi", "muli", "andi", "ori", "xori", "maxsi", "maxui", "minsi", "minui"]] ++
    [ "addui_extended" <-: [0#FixedWidthIntLike, 0#FixedWidthIntLike] ~> [0#FixedWidthIntLike, t "i1"]
    , "mulsi_extended" <-: [0#FixedWidthIntLike .& WidthGt (c 1), 0#FixedWidthIntLike] ~> [0#FixedWidthIntLike, 0#FixedWidthIntLike]
    , "mului_extended" <-: [0#IntLike, 0#IntLike] ~> [0#IntLike, 0#IntLike]
    , "extsi" <-: [0 # FixedWidthIntLike .& WidthLt (c 64)] ~> [1 # FixedWidthIntLike .& WidthGt (WidthOf 0)]
    , "extui" <-: [0 # FixedWidthIntLike .& WidthLt (c 64)] ~> [1 # FixedWidthIntLike .& WidthGt (WidthOf 0)]
    , "trunci" <-: [0 # FixedWidthIntLike .& WidthGt (c 1)] ~> [1 # FixedWidthIntLike .& WidthLt (WidthOf 0)]
    , "select" <-: [t "i1", 0#Any, 0#Any] ~> [0#Any]
    -- -- similar bug found in index_cast too as index_castui
    -- , "index_cast" <-: [0 # FixedWidthIntLike .| Is (MkT "index")] ~> [1 # XorWith 0 FixedWidthIntLike (Is (MkT "index"))]
    -- -- bug found in index_castui, disabling for now
    -- , "index_castui" <-: [0 # FixedWidthIntLike .| Is (MkT "index")] ~> [1 # XorWith 0 FixedWidthIntLike (Is (MkT "index"))]
     ]

basicArithGens :: (HasVarId s, HasTypeEnv s) => [MLIRGen s MOperation]
basicArithGens = standardLazyGenerators genConstant basicArithDescs

compoundGens :: (Scoping s, HasVarId s, HasTypeEnv s) => [MLIRGen s MOperation] -> [MLIRGen s MOperation]
compoundGens codeBlkGen = [genScfIf (genGeom codeBlkGen 10)]

-- for use in functions
ifStmtGens :: 
    (HasSemTable Symbol (Set.Set Symbol) s, HasFuncEnv s, Scoping s, HasVarId s, HasTypeEnv s)
    => [MLIRGen s MOperation]
ifStmtGens = basicArithGens ++ replicate 2 genFuncCallOp 

-- for use in main fn
ifStmtGensSem :: forall tInt tIndex tFloat ts t s. (
    ArithSemRequirements tInt tIndex tFloat t ts s,
    HasSemTable Symbol (Set.Set Symbol) s, HasFuncEnv s, Scoping s, HasVarId s, HasTypeEnv s)
    => [MLIRGen s MOperation]
ifStmtGensSem = arithSemGens @tInt @tIndex @ts ++ replicate 2 genFuncCallOp

computeArithScfInterpSem :: forall tInt tIndex tFloat t ts s.
    ArithSemRequirements tInt tIndex tFloat t ts s => MOperation -> s -> Either String (String, s)
computeArithScfInterpSem = runMOpStateWriter interpArithSem' embedArithSem'
    where
        embedArithSem' =
             (toSem @(Vector t) embedArithSem'
            . toSem @(Scf t) embedArithSem'
            . embedArith embedArithSem'
            . toSem @(Func t) embedArithSem') unrecognizedOp
        interpArithSem' =
              interpretFunc
            . interpretArith @tInt @tIndex @tFloat
            . interpretScf @tInt
            . interpretVector

withArithScfSem :: forall tInt tIndex tFloat t ts s.
    ArithSemRequirements tInt tIndex tFloat t ts s => MLIRGen s MOperation -> MLIRGen s MOperation
withArithScfSem = withWriterFailableSem @s @t (computeArithScfInterpSem @tInt @tIndex @tFloat @t @ts @s)

withArithScfSems :: forall tInt tIndex tFloat t ts s.
    ArithSemRequirements tInt tIndex tFloat t ts s => MLIRGen s [MOperation] -> MLIRGen s [MOperation]
withArithScfSems = inSequence (withArithScfSem @tInt @tIndex @tFloat @t @ts @s)

type ArithSemTypes = '[IntImpl, IndexImpl, FloatImpl, TensorImpl IntImpl, Poison]
type ArithSemValue = MLIRTypes ArithSemTypes
instance ArithSemRequirements IntImpl IndexImpl FloatImpl ArithSemValue ArithSemTypes (GenContext ArithSemValue)

addSem :: MLIRGen (GenContext ArithSemValue) MOperation -> MLIRGen (GenContext ArithSemValue) MOperation
addSem = withArithScfSem @IntImpl @IndexImpl @FloatImpl @ArithSemValue

addSems :: [MLIRGen (GenContext ArithSemValue) MOperation] -> [MLIRGen (GenContext ArithSemValue) MOperation]
addSems = map addSem

genArithSemModule :: Int -> MLIRGen (GenContext ArithSemValue) MOperation
genArithSemModule =
    let
        arithSemGens' = arithSemGens @IntImpl @IndexImpl @ArithSemTypes
        ifStmtGensMain = addSems $ ifStmtGensSem @IntImpl @IndexImpl @FloatImpl @ArithSemTypes
        ifStmtGensFn = ifStmtGens 
        semSeedOps = seedOps $ addSems arithConstants
        initMainOps = addSems (basicArithGens ++ arithConstants ++ arithSemGens' ++ compoundGens ifStmtGensMain)
        restMainOps = addSems (basicArithGens ++ arithConstants ++ arithSemGens' ++ compoundGens ifStmtGensMain ++ replicate 2 genFuncCallOp)
        funcSeedOps = seedOps arithConstants
        funcOps = basicArithGens ++ arithConstants ++ compoundGens ifStmtGensFn ++ replicate 2 genFuncCallOp
    in genModule (genAllFuncsWithMain
        (genOps semSeedOps initMainOps) 0.1
        (genOps funcSeedOps funcOps) 0.3 0.2 0.5 (withArithScfSem @IntImpl @IndexImpl @FloatImpl @ArithSemValue)
        (genOps noSeedOps restMainOps)
        (withArithScfSems @IntImpl @IndexImpl @FloatImpl @ArithSemValue genAllSnapshotOps))