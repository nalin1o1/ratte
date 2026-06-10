{-# LANGUAGE LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances, 
             FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE TypeApplications #-}

module Semantics.Interpreter.LinAlg where

import Ast

import Semantics.Interpreter.Base
import Semantics.Interpreter.Tensor

import Polysemy
import Polysemy.Fail
import AstPrinting

import Data.Maybe
import Data.Sum
import Data.Function
import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.Assignment
import Semantics.Embedding.InterpEffects.Scope
import Semantics.Embedding.LinAlg
import Semantics.Interpreter.Loops
import Dialect.Builtin
import Semantics.Interpreter.UB

toIterTypeEnum :: AttrValue -> IterType
toIterTypeEnum (StringAttr "parallel") = Parallel
toIterTypeEnum (StringAttr "reduction") = Reduction
toIterTypeEnum _ = error "toIterTypeEnum: unexpected iterator type"

genericLoopBody :: forall tX tXTensor ts t (r :: EffectRow) f. (
    Functor f, t ~ MLIRTypes ts, ShowMLIR t,
    CompoundStorage tX tXTensor,
    '[Poison, tX, tXTensor] :<: ts,
    Members '[Assignment t, Fail] r) =>
    f () -> Inspector f ->
    (f [t] -> Sem r (f [t])) ->
    [ValueId] -> [ValueId] -> [ValueId] -> ArrayIndices ->
    Sem r ()
--                             read     read+write  write
genericLoopBody fInit fIns rgn inOprnds outOprnds   resBufOprnds arrIdxs = do
    -- read from inVals/outVals for the region
    -- write region results to _both_ outVals and resBufVals
    inVals <- readValU @tXTensor @ts @t inOprnds
    outVals <- readValU @tXTensor @ts @t outOprnds
    resBufVals <- readValU @tXTensor @ts @t resBufOprnds
    -- read arr[i] by using arrIdx[i]
    let idxValues = zipWith readAt_ arrIdxs (inVals ++ outVals)
        rgnArgs = map (fromNullable @tX) idxValues
    rgnOuts :: f [t] <- rgn (rgnArgs <$ fInit)
    let fOutVs :: f [Maybe (tX ())] = fmap (map (project @tX @ts @())) rgnOuts
        outVs :: [Maybe (tX ())] = (fromJust . inspect fIns) fOutVs
        outputIdxs = drop (length arrIdxs - length outVs) arrIdxs
        newOutVals = zipWith3 (\ix vs bufs -> inject @tXTensor @ts $ writeAtMaybe_ ix vs bufs) outputIdxs outVs outVals
        newResBufVals = zipWith3 (\ix vs bufs -> inject @tXTensor @ts $ writeAtMaybe_ ix vs bufs) outputIdxs outVs resBufVals
    _ <- outOprnds ^::=* newOutVals
    _ <- resBufOprnds ^::=* newResBufVals
    return ()

interpretLinAlg :: forall tX tXTensor t ts (r :: EffectRow) a . (
    t ~ MLIRTypes ts,
    '[Poison, tX, tXTensor] :<: ts,
    MLIRTensor tX tXTensor,
    ShowMLIR t,
    Members '[Scope, Assignment t, Fail] r)
    => Sem (LinAlg t ': r) a -> Sem r a
interpretLinAlg = interpretH $ \case
    Generic rss rgn' oprnds' atrbs _ -> -- currently only supports single output types
        let (inputBufferVals, outputBufferVals) = getInputOutputVals oprnds' $ (getIntsRawData . fromJust) (atrbs `getAttr'` "operandSegmentSizes")
            affineMaps = map getAffineMap . getArrayAttr . fromJust $ getAttr' atrbs "indexing_maps"
            tmpOutBufferVals = map tmpValue rss
        in do
            -- create buffer to store results and intermediate computations
            outBuffers <- readValU @tXTensor @ts outputBufferVals
            let outBufferShapes = map (getShape @tX) outBuffers
                resBuffers = map (emptyTensor_ @tX @tXTensor) outBufferShapes
            _ <- rss ^:=*# map (inject @tXTensor @ts) resBuffers

            -- TODO: build up list of vector modifications to do in bulk
            rgnT <- bindT rgn'
            let rgnT' ft = rgnT ft & interpretLinAlg @tX @tXTensor
            oprndDims :: [ArrayShape] <- map (getShape @tX) <$> readValU @tXTensor @ts oprnds'
            f0 :: f () <- getInitialStateT
            fIns :: Inspector f <- getInspectorT

            withinScope Standard $ do
                -- temporarily assign tmpOutBufferVals (in a temporary scope)
                _ <- tmpOutBufferVals ^:=*# map (inject @tXTensor @ts) outBuffers
                raise $ withinScope Standard $
                    runLoopNest oprndDims affineMaps (
                        genericLoopBody @tX @tXTensor f0 fIns rgnT' inputBufferVals (map valName tmpOutBufferVals) (map valName rss))
            pureT []
    LinAlgYield oprnds -> readVal oprnds >>= pureT
    -- malformedOp -> fail $ "linag: unimplemented operation: " ++ show malformedOp