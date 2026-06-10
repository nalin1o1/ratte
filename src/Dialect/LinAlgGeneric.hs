{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE LiberalTypeSynonyms #-}
{-# LANGUAGE FlexibleContexts #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# HLINT ignore "Use head" #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE AllowAmbiguousTypes #-}

module Dialect.LinAlgGeneric where

import Ast
import MLIRGen hiding (modify)

import Dialect.LinAlg
import Dialect.Tensor
import Dialect.General

import Semantics.Capabilities
import Semantics.Embedding.InterpEffects.Scope
import Utils

import Control.Monad.Trans.Class
import Control.Monad
import Control.Lens hiding (Equality, from, to)
import Data.Char
import qualified Data.Map as M
import qualified Data.Set as S
import Control.Monad.State
import Data.Maybe
import Dialect.Builtin
import Semantics.Capabilities.ConcreteTypeEnvSem
import AstPrinting

genYield :: (HasVarId s, Scoping s, HasTypeEnv s) => [Type] -> MLIRGen s MOperation
genYield tys = do
    -- select from existing env for types
    vs <- valsOfTypes tys
    -- create yield op
    Single <$> operation "linalg.yield" vs [] (tys --> []) []

genAffineMap :: Int -> MLIRGen s AffineMap
genAffineMap nNests = 
    let inputs = map MkAffineVar $ take nNests [0..] in 
    do
        nOutDims <- chooseIntM (1, 3)
        outputs <- replicateM nOutDims (elementsM inputs)
        return $ MkAffineMap inputs outputs

-- basic match on the rank of the affine map
chooseTypeFromAffineMap :: HasTypeEnv s => AffineMap -> MLIRGen s Type
chooseTypeFromAffineMap (MkAffineMap _ outputs) =
    let tyDims = length outputs
    in getTensorTypes (tensorOfRank tyDims) >>= elementsM

genIterType :: MLIRGen s IterType
genIterType = elementsM [Reduction, Parallel]

data IndexLimits = Unlimited | Equals Int 
    deriving (Show, Eq)

compatibleLimits :: IndexLimits -> IndexLimits -> Bool
compatibleLimits _ Unlimited = True
compatibleLimits Unlimited _ = True
compatibleLimits (Equals x) (Equals y) = x == y

meetLimits :: IndexLimits -> IndexLimits -> Maybe IndexLimits
meetLimits Unlimited x = Just x
meetLimits x Unlimited = Just x
meetLimits (Equals x) (Equals y) = if x == y then Just (Equals x) else Nothing

type IndexConstraints = M.Map AffineVar IndexLimits

newtype MLIRGen_ s a = MG_ {getMG :: MLIRGen s a}
instance Functor (MLIRGen_ s) where
    fmap :: (a -> b) -> MLIRGen_ s a -> MLIRGen_ s b
    fmap f (MG_ m) = MG_ $ fmap f m
instance Applicative (MLIRGen_ s) where
    pure :: a -> MLIRGen_ s a
    pure = MG_ . pure
    (<*>) :: MLIRGen_ s (a -> b) -> MLIRGen_ s a -> MLIRGen_ s b
    MG_ f <*> MG_ x = MG_ $ f <*> x
instance Monad (MLIRGen_ s) where
    (>>=) :: MLIRGen_ s a -> (a -> MLIRGen_ s b) -> MLIRGen_ s b
    MG_ m >>= f = MG_ $ m >>= getMG . f

liftMG :: MLIRGen s a -> MLIRGen_ s a
liftMG = MG_

liftMGS :: MLIRGen s a -> StateT s' (MLIRGen_ s) a
liftMGS = lift . liftMG

pAnd :: (a -> Bool) -> (a -> Bool) -> a -> Bool
pAnd p1 p2 x = p1 x && p2 x

predicateFromLimit :: [IndexLimits] -> Type -> Bool
predicateFromLimit limits ty = case getConcreteShapeOfTensor ty of
    Nothing -> False
    Just s -> and $ zipWith checkLimit s limits
    where
        checkLimit :: Int -> IndexLimits -> Bool
        checkLimit _ Unlimited = True
        checkLimit x (Equals y) = x == y

type GenericMLIRGen s a = StateT (IndexConstraints, [AffineMap], [Type]) (MLIRGen_ s) a
data GenericGenResult = Success | Failure deriving (Show, Eq)

affineConstraint :: (HasTypeEnv s) => AffineMap -> GenericMLIRGen s (Type -> Bool)
affineConstraint affMap = do
    (cstrnts, _, _) <- get
    let limits = map (`getConstraint` cstrnts) (affineOutput affMap)
    return $ predicateFromLimit limits

chooseTTypeFromAffineMap :: (HasTypeEnv s) => AffineMap -> GenericMLIRGen s (Maybe Type)
chooseTTypeFromAffineMap affMap =
    let ttypeNDims = length $ affineOutput affMap
    in do
        affCstrnt <- affineConstraint affMap
        candidates <- liftMGS $ getTensorTypes (tensorOfRank ttypeNDims `pAnd` affCstrnt)
        if null candidates 
            then return Nothing 
            else Just <$> liftMGS (elementsM candidates)

clearGenericGenState :: GenericMLIRGen s ()
clearGenericGenState = put (M.empty, [], [])

getConstraint :: AffineVar -> IndexConstraints -> IndexLimits
getConstraint = M.findWithDefault Unlimited

addConstraint :: AffineVar -> IndexLimits -> IndexConstraints -> Maybe IndexConstraints
addConstraint _ Unlimited cstr = Just cstr
addConstraint av (Equals x) cstr = 
    if M.member av cstr then do 
        newLimit <- meetLimits (getConstraint av cstr) (Equals x)
        return $ M.insert av newLimit cstr
    else Just $ M.insert av (Equals x) cstr

addConstraints :: [AffineVar] -> [IndexLimits] -> IndexConstraints -> Maybe IndexConstraints
addConstraints [] [] cstr = Just cstr
addConstraints (av:avs) (lim:lims) cstr = do
    cstr' <- addConstraint av lim cstr
    addConstraints avs lims cstr'
addConstraints _ _ _ = Nothing

reifyConstraints :: AffineMap -> Type -> IndexConstraints -> Maybe IndexConstraints
reifyConstraints affMap tType = -- output dims of affinemap, combined with type gives equality constraints
    let ixLimits = map Equals $ fromJust $ getConcreteShapeOfTensor tType
        affVars = affineOutput affMap
    in addConstraints affVars ixLimits

-- one affine map -> one tensor input 
genLoopStructure :: (HasTypeEnv s) => Int -> Int -> Int -> GenericMLIRGen s GenericGenResult
genLoopStructure nRetries' nArgs' nLoops'  = gs nRetries' nArgs' nLoops' 
    where 
        gs :: (HasTypeEnv s) => Int -> Int -> Int -> GenericMLIRGen s GenericGenResult
        gs nRetries nArgs nLoops
            | nRetries > 0 && nArgs > 0 = do
                -- generate affine map at random (this defines constraints for the types)
                affMap <- liftMGS $ genAffineMap nLoops
                -- choose a type based on the existing constraints
                mTType <- chooseTTypeFromAffineMap affMap 
                case mTType of
                    -- verify chosen affine map doesnt violate existing constraints
                    --  if success: add affine map, types, and update constraints
                    Just tType -> do
                        (cstrnts, _, _) <- get
                        let mNewCstrs = reifyConstraints affMap tType cstrnts
                        case mNewCstrs of 
                            Nothing -> clearGenericGenState >> gs (nRetries - 1) nArgs' nLoops
                            Just newCstrs -> do
                                modify (\(_, as, ts) -> (newCstrs, as ++ [affMap], ts ++ [tType]))
                                gs nRetries (nArgs - 1) nLoops 
                    -- fail: no satisfiable type
                    Nothing -> clearGenericGenState >> gs (nRetries - 1) nArgs' nLoops
            | nArgs == 0 = checkGenericValidity
            | nRetries == 0 = return Failure
            | otherwise = error "genLoopStructure: invalid arguments"
        checkGenericValidity :: GenericMLIRGen s GenericGenResult
        checkGenericValidity = do
            (_, affMaps, _) <- get
            -- ensure affMaps has no unused variables
            let usedVars = S.fromList $ concatMap affineOutput affMaps
                allVars = S.fromList $ affineInput $ head affMaps -- all affine maps have the same input variables
            if usedVars == allVars then return Success else return Failure

-- create n affine maps based on the inputs:
-- - select output types based on the input
-- - for now: leave to the compiler to figure out the loop bounds
-- choose at random the iteration types
-- create the operation
genGenericBasic :: (
    HasTypeEnv s, HasVarId s, Scoping s
    ) => Int -> MLIRGen s [MOperation] -> MLIRGen s MOperation
genGenericBasic nRetries rgnOps = do
    nInputs <- chooseIntM (1, 4)
    nOutputs <- chooseIntM (1, 2)
    let nArgs = nInputs + nOutputs
    nLoops <- chooseIntM (1, nArgs)
    (runRes, (_, affineMaps, chosenTTypes)) <- getMG $ 
        runStateT (genLoopStructure nRetries nArgs nLoops) (M.empty, [], [])
    case runRes of
        Failure -> return noOp
        Success -> do
            Single baseOp <- getOps $ do
                opArgs <- mapM (getBufferFor "linalg.generic") chosenTTypes
                let inputArgs = concat $ take nInputs opArgs
                    outputArgs = concat $ drop nInputs opArgs
                destinationStyleOp "linalg.generic" inputArgs outputArgs
            let chosenTypes = map _tensorElemTy chosenTTypes
                outputTypes = drop nInputs chosenTypes
            opRgn :: Region <- region IsolatedFromAbove [
                blockT "gbb0" chosenTypes (rgnOps `snocM` genYield outputTypes)
                ]
            iterTypes <- replicateM nLoops (map toLower . show <$> genIterType)
            return $ Single (
                baseOp & regions .~ [opRgn] & attrs <>~ [
                      "indexing_maps" :^ ArrayAttr (map AffineMapAttr affineMaps)
                    , "iterator_types" :^ ArrayAttr (map StringAttr iterTypes)
                ])

-- (IndexConstraints: constraints on AffineVar's ranges
--  [AffineMap]: list of affine maps to be used in this generic op
--  [ValueId]: list of values to be used in this generic op)
type GenericMLIRGen' s a = StateT (IndexConstraints, [AffineMap], [ValueId]) (MLIRGen_ s) a

clearGenericGenState' :: GenericMLIRGen' s ()
clearGenericGenState' = put (M.empty, [], [])

reifyConstraints' :: AffineMap -> [Int] -> IndexConstraints -> Maybe IndexConstraints
reifyConstraints' affMap cShape = -- output dims of affinemap, combined with type gives equality constraints
    let ixLimits = map Equals cShape
        affVars = affineOutput affMap
    in addConstraints affVars ixLimits

predicateFromLimit' :: [IndexLimits] -> ConcreteType -> Bool
predicateFromLimit' _ (Other _) = False
predicateFromLimit' limits (CT is _) = and $ zipWith checkLimit is limits
    where
        checkLimit :: Int -> IndexLimits -> Bool
        checkLimit _ Unlimited = True
        checkLimit x (Equals y) = x == y

affineConstraint' :: forall tX tXTensor ts s. (
    HasConcreteTypeEnvSem tX tXTensor ts s
    ) => AffineMap -> GenericMLIRGen' s (ConcreteType -> Bool)
affineConstraint' affMap = do
    (cstrnts, _, _) <- get
    let limits = map (`getConstraint` cstrnts) (affineOutput affMap)
    return $ predicateFromLimit' limits

chooseTensorValForAffineMap' :: forall tX tXTensor ts s. (
    HasConcreteTypeEnvSem tX tXTensor ts s
    ) => AffineMap -> GenericMLIRGen' s (Maybe ValueId)
chooseTensorValForAffineMap' affMap =
    let ttypeNDims = length $ affineOutput affMap
    in do
        affCstrnts <- affineConstraint' @tX @tXTensor @ts affMap
        liftMGS $ chooseKeyWithValueWhere @ValueId @ConcreteType (
            rankIs ttypeNDims `pAnd` affCstrnts)

-- one affine map -> one tensor input 
genLoopStructure' :: forall tX tXTensor ts s. (
    HasConcreteTypeEnvSem tX tXTensor ts s
    ) => Int -> Int -> Int -> GenericMLIRGen' s GenericGenResult
genLoopStructure' nRetries' nArgs' nLoops' = gs nRetries' nArgs' nLoops'
    where
        gs :: Int -> Int -> Int -> GenericMLIRGen' s GenericGenResult
        gs nRetries nArgs nLoops
            | nRetries > 0 && nArgs > 0 = do
                -- generate affine map at random (this defines constraints for the types)
                affMap <- liftMGS $ genAffineMap nLoops
                -- choose a value that can be indexed by this affinemap based on the existing constraints
                mVid <- chooseTensorValForAffineMap' @tX @tXTensor @ts affMap
                case mVid of
                    -- verify chosen affine map doesnt violate existing constraints
                    --  if success: add affine map, types, and update constraints
                    Just vid -> do
                        (cstrnts, _, _) <- get
                        mVConcreteType <- liftMGS $ valueOf @ValueId @ConcreteType vid
                        let vCShape = maybe (error $ "expected Tensor type for " ++ show vid) concreteShape mVConcreteType
                            mNewCstrs = reifyConstraints' affMap vCShape cstrnts
                        case mNewCstrs of
                            Nothing -> clearGenericGenState' >> gs (nRetries - 1) nArgs' nLoops
                            Just newCstrs -> do
                                modify (\(_, as, vs) -> (newCstrs, as ++ [affMap], vs ++ [vid]))
                                gs nRetries (nArgs - 1) nLoops
                    -- fail: no value that can be indexed by the chosen `affMap`
                    Nothing -> clearGenericGenState' >> gs (nRetries - 1) nArgs' nLoops
            | nArgs == 0 = checkGenericValidity
            | nRetries == 0 = return Failure
            | otherwise = error "genLoopStructure: invalid arguments"
        checkGenericValidity :: GenericMLIRGen' s GenericGenResult
        checkGenericValidity = do
            (_, affMaps, _) <- get
            -- ensure affMaps has no unused variables
            let usedVars = S.fromList $ concatMap affineOutput affMaps
                allVars = S.fromList $ affineInput $ head affMaps -- all affine maps have the same input variables
            if usedVars == allVars then return Success else return Failure

genGeneric' :: forall tX tXTensor ts s . (
    HasConcreteTypeEnvSem tX tXTensor ts s, HasTypeEnv s, HasVarId s, Scoping s
    ) => Int -> MLIRGen s [MOperation] -> MLIRGen s MOperation
genGeneric' nRetries rgnOps = do
    nInputs <- chooseIntM (1, 4)
    nOutputs <- chooseIntM (1, 2)
    let nArgs = nInputs + nOutputs
    nLoops <- chooseIntM (1, nArgs)
    (runRes, (_, affineMaps, vids)) <- getMG $
        runStateT (genLoopStructure' @tX @tXTensor @ts nRetries nArgs nLoops) (M.empty, [], [])
    case runRes of
        Failure -> return noOp
        Success -> do
            mTys :: [Maybe Type] <- mapM valueOf vids
            let tys :: [Type] = map (fromMaybe (error $ "not all " ++ showMlirTuple vids ++ " are in the type table")) mTys
            Single baseOp <- getOps $ do
                let argVals = zipWith MkVal tys vids
                    inputArgs = take nInputs argVals
                    outputArgs = drop nInputs argVals
                destinationStyleOp "linalg.generic" inputArgs outputArgs
            let rgnInputTypes = map _tensorElemTy tys
                rgnYieldTypes = drop nInputs rgnInputTypes
            opRgn :: Region <- region IsolatedFromAbove [
                blockT "gbb0" rgnInputTypes (rgnOps `snocM` genYield rgnYieldTypes)
                ]
            iterTypes <- replicateM nLoops (map toLower . show <$> genIterType)
            return $ Single (
                baseOp & regions .~ [opRgn] & attrs <>~ [
                      "indexing_maps" :^ ArrayAttr (map AffineMapAttr affineMaps)
                    , "iterator_types" :^ ArrayAttr (map StringAttr iterTypes)
                ])