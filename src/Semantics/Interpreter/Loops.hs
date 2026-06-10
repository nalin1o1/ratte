{-# LANGUAGE BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances, FlexibleContexts, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Interpreter.Loops where

import Ast

import AstPrinting

import Prelude as P
import Data.Map as M
import Data.List as L
import Dialect.Builtin
import Data.Maybe

-- for linalg.generic operations, the loop bounds are inferred from the affine maps.
-- outputs of the affine map is the memory access, which must always be in range
-- requirements for the affine map expression:
-- - because the expression is used for range, it must be inspectable, therefore it should
--      be a deep embedding
-- - we can probably do some rearranging of the expressions to get the bounds, but that's 
--      for the future
type DimType = Int
type ArrayShape = [DimType]

type IxType = Int
type ArrayIndex = [IxType]
type LoopIndex = [IxType]
type ArrayIndices = [ArrayIndex]

class CompoundStorage bt t where
    readAt_ :: ArrayIndex -> t () -> Maybe (bt ())
    writeAt_ :: ArrayIndex -> bt () -> t () -> t ()
    writeAtMaybe_ :: ArrayIndex -> Maybe (bt ()) -> t () -> t ()

    getShape :: t () -> ArrayShape
    getOffset :: t () -> IxType
    getStrides :: t () -> [IxType]

nestedForLoopIndices :: [Int] -> [LoopIndex]
nestedForLoopIndices (b:bs) = [i : idxs | i <- [0..(b-1)], idxs <- nestedForLoopIndices bs]
nestedForLoopIndices [] = [[]]

getDefinedIndices :: forall bt t. CompoundStorage bt t => t () -> [LoopIndex]
getDefinedIndices cs =
    let shape = getShape @bt cs
        allIndices = nestedForLoopIndices shape
    in L.filter (\ix -> isJust (readAt_ @bt ix cs)) allIndices

getArrayIndices :: LoopIndex -> [AffineMap] -> ArrayIndices
getArrayIndices li' = P.map (applyAffineMap li')
    where
        -- simplified version of Affine Map where outputs are permuatations of inputs
        -- and converting this to indexing is just li ! (x-1)
        applyAffineMap :: LoopIndex -> AffineMap -> ArrayIndex
        applyAffineMap li am = P.map ((li L.!!) . affineVarName) (affineOutput am)

inferVarBounds :: [ArrayShape] -> [AffineMap] -> M.Map AffineVar Int
inferVarBounds (ds:dss) (am:ams) =
    let subBounds = inferVarBounds dss ams
        outArgs = affineOutput am
        newBounds = M.fromList $ P.zip outArgs ds
    in M.union newBounds subBounds
inferVarBounds [] [] = M.empty
inferVarBounds _ _ = error "inferVarBounds: mismatched dimensions and affine maps"

getLoopIndices :: [ArrayShape] -> [AffineMap] -> [ArrayIndices]
getLoopIndices dss ams =
    let varBounds = inferVarBounds dss ams
        loopBounds = P.map (varBounds M.!) ((affineInput . L.head) ams)
        loopIndices = nestedForLoopIndices loopBounds
    in [getArrayIndices li ams | li <- loopIndices]

-- turn indexing map into a loop nest
-- affinemap = (d0, d1, ..., dn) -> (e(d1), e(e2), ..., e(dn))
-- loop nest executes region based on the indices
--                          arrays          index maps     affineMaps create indices
runLoopNest :: (Monad m) => [ArrayShape] -> [AffineMap] -> (ArrayIndices -> m ()) -> m ()
runLoopNest dss ams f =
    let loopIndices = getLoopIndices dss ams
    in P.foldl (>>) (return mempty) (P.map f loopIndices)

getInputOutputVals :: [ValueId] -> [Integer] -> ([ValueId], [ValueId])
getInputOutputVals allOprnds [nIn, _] =
    let outputs = L.drop (fromInteger nIn) allOprnds
        inputs = L.take (fromInteger nIn) allOprnds
    in (inputs, outputs)
getInputOutputVals _ attrVals = error $ "getOutputVals - unexpected attribute: " ++ showMlirTuple attrVals

--                 indexing_maps for vi      iter_type for di  
arrayAccessType :: [(ValueId, AffineMap)] -> M.Map AffineVar IterType -> [(ValueId, IterType)]
arrayAccessType ((vid, vm):vms) iterType = (vid, getIteratorType (affineOutput vm) iterType) : arrayAccessType vms iterType
    where
        getIteratorType :: [AffineVar] -> M.Map AffineVar IterType -> IterType
        getIteratorType accessVars iType =
            let accesses = P.map (iType M.!) accessVars
                isReduction = elem Reduction accesses
            in if isReduction then Reduction else Parallel
arrayAccessType [] _ = []

identityAffineMap :: [AffineVar] -> AffineMap
identityAffineMap vs = MkAffineMap vs vs

fullNestedLoop :: Int -> AffineMap
fullNestedLoop n = identityAffineMap [MkAffineVar i | i <- [0..n-1]]