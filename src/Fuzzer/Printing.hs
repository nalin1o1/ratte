{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE AllowAmbiguousTypes #-}

module Fuzzer.Printing where

import Ast
import MLIRGen
import Data.Maybe
import Semantics.Capabilities.TypeEnv
import Semantics.Capabilities.VarId
import Semantics.ScopedTable

import Control.Lens hiding (Equality, from, to)
import Constraint
import Semantics.Capabilities
import Dialect.General
import Dialect.Builtin
import Semantics.Interpreter.Loops
import AstPrinting
import Semantics.Embedding.Base
import Semantics.Interpreter.Arith
import Data.Sum

import Dialect.Tensor

tensorPrintFnCallAttr :: Type -> AttrValue
tensorPrintFnCallAttr ty
    | intLike ty = FlatSymbolRefAttr $ "printMemrefI" ++ show (widthOfType ty)
    | floatLike ty = FlatSymbolRefAttr $ "printMemrefF" ++ show (widthOfType ty)
    | otherwise = error $ "tensors can only be printed if elements are int or " ++
                          "float types (with width a multiples of 8)"

printOpStr :: (HasTypeEnv s, HasVarId s) => String -> MLIRGen' s [Value]
printOpStr str = operation' "vector.print" [] ["stringLiteral" :^ StringAttr str] ([]-->[]) []

printSSAName :: (HasVarId s, HasTypeEnv s) => ValueId -> MLIRGen' s [Value]
printSSAName vid = printOpStr ("%" ++ show (idx vid) ++ "=")

printFullTensor :: (HasVarId s, HasTypeEnv s) => ValueId -> Type -> MLIRGen' s [Value]
printFullTensor vid vty = do
    [p] <- operation' "tensor.cast" [MkVal vty vid] [] ([vty]-->[MkTensorType D (_tensorElemTy vty)]) []
    operation' "func.call" [p] ["callee" :^ tensorPrintFnCallAttr (_tensorElemTy vty)] ([valType p]-->[]) []

tensorPrintFns :: (HasVarId s, HasTypeEnv s, Scoping s) => MLIRGen s [MOperation]
tensorPrintFns = mapM getTensorPrintFn [
        MkTensorType D I64,
        MkTensorType D I32,
        MkTensorType D F64,
        MkTensorType D F32
        ]

printRegularVal :: (HasVarId s, HasTypeEnv s) => ValueId -> Type -> MLIRGen' s [Value]
printRegularVal vid vty = do
    operation' "vector.print" [MkVal vty vid] [] ([vty]-->[]) []

makeSnapshot :: (HasVarId s, HasTypeEnv s) => ValueId -> Type -> MLIRGen s MOperation
makeSnapshot vid vty = getOps $ do
    _ <- printSSAName vid
    case vty of
        MkTensorType {} -> printFullTensor vid vty
        _               -> printRegularVal vid vty

genAllSnapshotOps :: (HasVarId s, HasTypeEnv s) => MLIRGen s [MOperation]
genAllSnapshotOps = do
    -- print everything in the current typing env
    varTypes <- tableAsList <$> getVisible
    mapM (uncurry makeSnapshot) varTypes

-- ===================================================================

usageSnapshot :: (HasVarId s, HasTypeEnv s, HasUsageStatus s) 
    => [Usage] -> (ValueId -> Type -> MLIRGen s MOperation) -> MLIRGen s [MOperation]
usageSnapshot usage snapshotFn = do
    varTypes <- getVisible
    usageStatus <- tableAsList <$> getVisible
    sequence [snapshotFn vid (varTypes ! vid) | (vid, vuse) <- usageStatus, vuse `elem` usage]

genAllUsageSnapshotOps :: (HasVarId s, HasTypeEnv s, HasUsageStatus s) => [Usage] -> MLIRGen s [MOperation]
genAllUsageSnapshotOps usage = usageSnapshot usage makeSnapshot

-- ===================================================================

snapshotAtIdx :: forall tInt t ts s . (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt,
    '[tInt] :<: ts,
    Eq t, HasVarId s, HasSem t s, HasTypeEnv s)
    => ValueId -> ArrayIndex -> MLIRGen s MOperation
snapshotAtIdx tsorVal ixs = do
    mop <- mkExtract @tInt @t tsorVal ixs
    let extractOp = getLastOp mop
        MkVal vty vn = head $ extractOp ^. results
    snapshotOps <- getOps $ do
        _ <- printOpStr $ "%" ++ show (idx tsorVal) ++ show ixs ++ "="
        printRegularVal vn vty
    return $ Seq [mop, snapshotOps]

genStorageDefinedSnapshots :: forall tX tXC tInt ts s t. (
    t ~ MLIRTypes ts, ShowMLIR t, Eq t,
    MLIRInt tInt, CompoundStorage tX tXC,
    '[tInt, tX, tXC] :<: ts,
    HasVarId s, HasTypeEnv s, HasSem t s
    ) => Int -> Value -> MLIRGen s MOperation
genStorageDefinedSnapshots n (MkVal _ vid) = do
    -- find the well-defined indices of the value 
    vidVal <- valueOfUnsafe @ValueId @t vid
    let tsor = fromJust $ project @tXC @ts vidVal
        definedIdxs = getDefinedIndices @tX tsor
    -- choose some random valid ones for printing
    ixs <- if n < length definedIdxs 
            then definedIdxs `chooseN'` n
            else return definedIdxs
    Seq <$> mapM (snapshotAtIdx @tInt @t vid) ixs

makeDefinedSnapshot :: forall tInt tX tXC t ts s . (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt,
    CompoundStorage tX tXC,
    '[tInt, tX, tXC] :<: ts,
    Eq t, HasVarId s, HasSem t s, HasTypeEnv s)
    => ValueId -> Type -> MLIRGen s MOperation
makeDefinedSnapshot vid vty = case vty of
    MkTensorType {} -> genStorageDefinedSnapshots @tX @tXC @tInt @ts 5 (MkVal vty vid)
    _ -> getOps $ printRegularVal vid vty

genAllUsedDefinedSnapshotOps :: forall tInt tX tXC t ts s . (
    t ~ MLIRTypes ts, ShowMLIR t,
    MLIRInt tInt,
    CompoundStorage tX tXC,
    '[tInt, tX, tXC] :<: ts,
    Eq t, HasVarId s, HasSem t s, HasTypeEnv s, HasUsageStatus s)
    => [Usage] -> MLIRGen s [MOperation]
genAllUsedDefinedSnapshotOps usage = usageSnapshot usage (makeDefinedSnapshot @tInt @tX @tXC @t)