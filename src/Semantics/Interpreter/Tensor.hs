{-# LANGUAGE LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances, 
             FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE TypeApplications #-}
{-# OPTIONS_GHC -Wall #-}

module Semantics.Interpreter.Tensor where

import Ast

import Constraint ( extractConcreteShape )
import Semantics.Interpreter.Base
import Semantics.Interpreter.Arith

import Polysemy
import Polysemy.Fail
import AstPrinting

import Prelude as P
import Data.List as L
import Data.Sum
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.Assignment
import Semantics.Embedding.InterpEffects.Scope
import Semantics.Embedding.Tensor
import Semantics.Embedding.Debug
import Semantics.Interpreter.Loops

import Polysemy.Internal.Tactics
import Data.Function
import Data.Maybe
import Semantics.Interpreter.UB

-- means: t has tensor types of form tensor<...xbt>
class CompoundStorage bt t => MLIRTensor bt t where
    emptyTensorInit_ :: bt () -> ArrayShape -> t ()
    emptyTensor_ :: ArrayShape -> t ()

class MLIRTensorConstant t where
    constantt_ :: AttrValue -> t ()

fillShape :: TensorShape -> [Int] -> Maybe [Int]
fillShape (C ds) = fillDims ds
fillShape D = const Nothing

fillDims :: [Dimension] -> [Int] -> Maybe [Int]
fillDims ds [] = extractConcreteShape ds
fillDims (U : ds) (i : is) = (i :) <$> fillDims ds is
fillDims (I d : ds) is = (d :) <$> fillDims ds is
fillDims _ _ = Nothing

dynamicShape :: forall tX tXTensor tIndex ts t (r :: EffectRow) f m (e :: Effect) a. (
    Functor f,
    t ~ MLIRTypes ts, ShowMLIR t,
    '[tIndex, tX, tXTensor] :<: ts,
    MLIRIndex tIndex, MLIRTensor tX tXTensor, MLIRTensorConstant tXTensor,
    Members '[Assignment t, Fail] r)
    => String -> Value -> [ValueId] -> ([Int] -> Sem (Tactics f m (e : r) : r) a) -> Sem (Tactics f m (e : r) : r) a
dynamicShape oprName res vs onFullShape = do
    vls <- readValU @tIndex @ts vs
    let dynDims = L.map (fromIntegral . reprVal) vls
        fullShape = (_tensorShape . valType) res `fillShape` dynDims
    case fullShape of
        Just dynShape -> onFullShape dynShape
        Nothing -> fail $ oprName ++ ": shape is dynamic or mismatched"

generateLoopBody :: forall tIndex tX tXTensor ts t (r :: EffectRow) f. (
    Functor f, t ~ MLIRTypes ts, ShowMLIR t,
    MLIRIndex tIndex,
    CompoundStorage tX tXTensor,
    '[tX, tXTensor, tIndex] :<: ts,
    Members '[Assignment t, Fail] r) =>
        f () -> Inspector f ->
        (f [t] -> Sem r (f [t])) ->
        Value -> ArrayIndices ->
        Sem r ()
generateLoopBody fInit fIns' rgn' outBufVal [arrIdx] = do
    -- inject idx into :: t
    let rgnArgs = L.map (inject @tIndex @ts . indexVal) arrIdx
    rgnOuts :: f [t] <- rgn' (rgnArgs <$ fInit)
    let fOutVs :: f [tX ()] = fmap (L.map (fromJust . project @tX @ts @())) rgnOuts
        outV :: tX () = case (fromJust . inspect fIns') fOutVs of
            [v] -> v
            _ -> error "tensor.generate: unexpected number of outputs"
    [outBuf] <- readValU @tXTensor @ts [valName outBufVal]
    _ <- outBufVal ^:= inject @tXTensor @ts (writeAt_ arrIdx outV outBuf)
    return ()
generateLoopBody _ _ _ _ _ = fail "tensor.generate: expected only 1 index for tensor generation"

interpretTensor :: forall tX tXTensor tIndex ts t (r :: EffectRow) a . (
    t ~ MLIRTypes ts,
    '[Poison, tIndex, tX, tXTensor] :<: ts,
    MLIRIndex tIndex, MLIRTensor tX tXTensor, MLIRTensorConstant tXTensor,
    ShowMLIR t,
    Members '[Scope, Assignment t, Fail, Debug t] r)
    => Sem (Tensor t ': r) a -> Sem r a
interpretTensor = interpretH $ \case
    TensorConstant [rs] ["value" :^ av] -> rs ^:=# inject @tXTensor @ts (constantt_ av)
    TensorGenerate [res] vs rgn -> dynamicShape @tX @tXTensor @tIndex "tensor.generate" res vs (
        \dynShape -> do
            f0 :: f () <- getInitialStateT
            fIns :: Inspector f <- getInspectorT
            rgnTInit <- bindT rgn
            let rgnT ft = rgnTInit ft & interpretTensor @tX @tXTensor @tIndex
                n = length dynShape
            -- create output buffer
            _ <- res ^:=# inject (emptyTensor_ @tX @tXTensor dynShape)
            -- fill output buffer
            _ <- raise $ withinScope Standard $
                runLoopNest [dynShape] [fullNestedLoop n] (generateLoopBody @tIndex @tX @tXTensor f0 fIns rgnT res)
            pureT [])
    Cast [res] [v] -> do
        [t] <- readVal @t [v]
        res ^:=# t -- essentially just a copy (no change of repr)
    Extract [res] (tsorIdx : idxs) -> do
        [tsor] <- readValU @tXTensor @ts [tsorIdx]
        idxs' <- readValU @tIndex @ts idxs
        let intIdxs :: ArrayIndex = L.map (fromIntegral . reprVal) idxs'
        res ^:=# fromNullable @tX (readAt_ intIdxs tsor)
    TensorInsert [res] (val : tsorVal : idxs) -> do
        [tsor] <- readValU @tXTensor @ts [tsorVal]
        idxs' <- readValU @tIndex @ts idxs
        let intIdxs :: ArrayIndex = L.map (fromIntegral . reprVal) idxs'
        [v] <- readValU @tX @ts [val]
        res ^:=# inject @tXTensor @ts (writeAt_ intIdxs v tsor)
    Dim [res] [tsorVal, ix] -> do
        [tsor] <- readValU @tXTensor @ts [tsorVal]
        [ix'] <- readValU @tIndex @ts [ix]
        let tsorShape = getShape @tX tsor
        res ^:=# inject @tIndex @ts (indexVal (tsorShape !! fromIntegral (reprVal ix')))
    TensorEmpty [res] vs ->
        dynamicShape @tX @tXTensor @tIndex "tensor.empty" res vs (\dynShape ->
            res ^:=# inject (emptyTensor_ @tX @tXTensor dynShape))
    TensorYield vs -> readVal @t vs >>= pureT
    malformedOp -> fail $ "tensor: unimplemented operation: " ++ show malformedOp