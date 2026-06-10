{-# LANGUAGE RecordWildCards #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE TypeApplications #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# HLINT ignore "Redundant if" #-}

module Dialect.Func where

import qualified Data.Map as Map
import qualified Data.Set as Set

import Control.Lens hiding (view, matching, elements, from, to)

import Ast
import MLIRGen
import Semantics.Capabilities
import Semantics.ScopedTable
import Semantics.Embedding.InterpEffects.Scope
import Dialect.General
import Control.Monad
import Data.Maybe (fromMaybe)
import Constraint
import Distribution
import Debug.Trace

-- for foreign functions 
makeFuncFuncStubOp :: (HasVarId s, HasTypeEnv s, Scoping s) => Type -> Symbol -> MLIRGen s MOperation
makeFuncFuncStubOp ft fname = Single <$> operation "func.func" []
    ["sym_name" :^ StringAttr fname, "function_type" :^ TypeAttr ft, "sym_visibility" :^ StringAttr "private"]
        ([]-->[]) [region IsolatedFromAbove []]

makeFuncFuncOp :: (HasVarId s, HasTypeEnv s) => Type -> Symbol -> MLIRGen s Region -> MLIRGen s MOperation
makeFuncFuncOp ft fname rgn = Single <$> operation "func.func" []
        ["sym_name" :^ StringAttr fname, "function_type" :^ TypeAttr ft]
        ([]-->[]) [rgn]

cstrMainFuncFuncOp :: Type -> Symbol -> [MOperation] -> MOperation
cstrMainFuncFuncOp ft fname ops = 
    let terminator = MkOp [] "func.return" [] [] [] [] ([]-->[])
    in Single $ MkOp [] "func.func" [] [] [MkRegion [MkBlock "bb0" [] (collapse ops ++ [terminator])]]
        ["sym_name" :^ StringAttr fname, "function_type" :^ TypeAttr ft]
        ([]-->[])

funcFuncRegion :: (Scoping s) => Symbol -> MLIRGen s Block -> MLIRGen s Region
funcFuncRegion sym genBlk = locally currentFn (const $ Just sym) $ region IsolatedFromAbove [genBlk]

funcFuncBlock :: (Scoping s, HasVarId s, HasTypeEnv s) => MLIRGen s [Value] -> MLIRGen s [MOperation] -> MLIRGen s Block
funcFuncBlock blkArgsGen genMOps = do
    blkArgs <- blkArgsGen
    let blkArgsTys = map valType blkArgs
        blkBody = do
            blkBody' <- genMOps
            blkRet <- genTerminator blkArgsTys "func.return"
            return $ blkBody' ++ [blkRet]
    block "bb0" blkArgs blkBody

funcFuncArgsGen :: (HasTypeEnv s, HasVarId s) => [Type] -> MLIRGen s [Value]
funcFuncArgsGen = values

genFuncFuncOp :: (HasVarId s, HasTypeEnv s, Scoping s) => MLIRGen s [MOperation] -> Symbol -> Type -> MLIRGen s MOperation
genFuncFuncOp genMOps fn ft = case ft of
    MkFuncType {..} -> makeFuncFuncOp ft fn $ funcFuncRegion fn $ do
            -- add block variables to be in scope
            args <- values fromT
            let funcBody = do
                    mops <- genMOps
                    ret <- genTerminator toT "func.return"
                    return $ mops ++ [ret]
            block "bb0" args funcBody
    _ -> genError "genFuncFuncOp must generate a Function type"

-- see if the new edge caller->callee introduces a cycle:
-- to check this: check whether there is a path callee ~> caller
nonRecursive :: Map.Map Symbol (Set.Set Symbol) -> Symbol -> Symbol -> Bool
nonRecursive cg' caller callee = (caller /= callee) && not (reachable cg' Set.empty caller callee)

-- reachable t s <=> path s ~> t exists
reachable :: Map.Map Symbol (Set.Set Symbol) -> Set.Set Symbol -> Symbol -> Symbol -> Bool
reachable cg visited t s 
    | s == t    = True
    | otherwise = 
        let unvisitedNeighbours = Map.findWithDefault Set.empty s cg `Set.difference` visited
        in if Set.null unvisitedNeighbours
            then False
            else or $ Set.map (reachable cg (Set.insert s visited) t) unvisitedNeighbours

nonRecursiveCalls :: (HasSemTable Symbol (Set.Set Symbol) s) => [Symbol] -> MLIRGen s [Symbol]
nonRecursiveCalls callees = do
    cgm <- tableAsMap <$> useSem
    mcaller <- view currentFn
    return $ case mcaller of
        Just caller -> filter (nonRecursive cgm caller) callees
        Nothing -> []

callableFuncs :: Set.Set Type -> Map.Map Symbol Type -> [Symbol]
callableFuncs tys = Map.keys . Map.filter (isCallable tys)
    where
        isCallable :: Set.Set Type -> Type -> Bool
        isCallable tys' MkFuncType {..} = Set.fromList fromT `Set.isSubsetOf` tys'
        isCallable _ _ = error "function table has a non-function type entry: "

getCallableFuncs :: (HasFuncEnv s, HasTypeEnv s) => MLIRGen s [Symbol]
getCallableFuncs = do
    -- find existing function types
    fnEnv <- tableAsMap <$> useSem
    -- get all types visible as a set
    types <- Set.fromList . Map.elems . tableAsMap <$> getVisible @ValueId
    return $ callableFuncs types fnEnv

getValidCalls :: 
    (HasFuncEnv s, HasTypeEnv s, HasSemTable Symbol (Set.Set Symbol) s) => 
    MLIRGen s [Symbol]
getValidCalls = getCallableFuncs >>= nonRecursiveCalls

addToCallGraph :: (HasSemTable Symbol (Set.Set Symbol) s) => Symbol -> MLIRGen s ()
addToCallGraph fn = do
    mcf <- view currentFn
    case mcf of
        Nothing -> return ()
        Just cf -> putIntoWith Set.union cf (Set.singleton fn)

genFuncCallOp :: (
        HasVarId s, 
        HasTypeEnv s, 
        HasFuncEnv s, 
        HasSemTable Symbol (Set.Set Symbol) s
        ) => 
    MLIRGen s MOperation
genFuncCallOp = do
    ss <- getValidCalls
    case ss of
        [] -> return noOp
        _ -> do
            chosenFn <- elementsM ss
            fnTy <- useSem <!> return chosenFn
            Single genOp <- case fnTy of
                MkFuncType {..} -> genPassthroughOp (fromT --> toT) "func.call"
                _ -> genError $ "chosen function: @" ++ chosenFn ++ " is not a function symbol."
            addToCallGraph chosenFn
            return $ Single $ attrs .~ ["callee" :^ FlatSymbolRefAttr chosenFn] $ genOp

genFuncType :: (HasFuncId s, HasTypeEnv s, HasFuncEnv s) => MLIRGen s (Symbol, Type)
genFuncType = do
    -- up to 5 inputs
    nins <- chooseIntM (1, 5)
    -- up to 3 outputs
    nouts <- chooseIntM (1, 3)
    -- choose in/out requirements to generate from existing types only
    -- to ensure function generation is possible
    mIns <- replicateM nins $ chooseValueWhere @ValueId anyType
    let ins = map (fromMaybe (error "current environment has no values, and so cannot generate functions.")) mIns
    outs <- replicateM nouts $ elementsM ins
    fn <- getFreshFuncName
    let ft = MkFuncType ins outs
    -- place function into func env: allows it to be called
    putInto fn ft
    return (fn, ft)

genFuncs :: (HasVarId s, HasFuncId s, HasTypeEnv s, HasFuncEnv s, Scoping s) 
    => (MLIRGen s MOperation -> MLIRGen s MOperation) 
        -> Int -> (Int, Int) 
        -> (Int -> MLIRGen s [MOperation]) 
        -> MLIRGen s [MOperation]
genFuncs funcSem nTot (nLo, nHi) bodyGen = do
    -- choose functions to generate and their types.
    nfuncs <- chooseIntM (nTot `roughDiv` nHi, nTot `roughDiv` nLo)
    fts <- replicateM nfuncs genFuncType
    -- generate function bodies
    trace ("n=" ++ show nTot ++ " nfuncs=" ++ show nfuncs) $ return ()
    mapM (funcSem . uncurry (genFuncFuncOp $ bodyGen $ nTot `div` nfuncs)) fts