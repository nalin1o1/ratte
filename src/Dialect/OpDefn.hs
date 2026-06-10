{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE TemplateHaskell #-}
{-# LANGUAGE RecordWildCards #-}
{-# LANGUAGE LambdaCase #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE TypeApplications #-}

module Dialect.OpDefn where

import Ast
import MLIRGen
import Constraint
import Semantics.Capabilities

import Test.QuickCheck

import Control.Lens hiding (elements, from, to, (#))
import Data.Map hiding (map)
import Control.Monad
import Dialect.General hiding (tell)

import qualified Control.Monad.Trans.Reader as RT

import Polysemy
import Polysemy.State
import Polysemy.Writer

-- DIALECT DEFINITIONS
-- interpretation as Map TypeId Type
data TypeVar = Ty Type | Of TypeConstraint TypeId
makeLenses ''TypeVar
data OpTypeDesc = MkOpTyDesc { _fromDesc :: [TypeVar], _toDesc :: [TypeVar] }
makeLenses ''OpTypeDesc
data OpDesc = MkOpDesc { _operName :: String, _opTyDesc :: OpTypeDesc }
makeLenses ''OpDesc
data DialectDesc = MkDialectDesc { _dialectName :: String, _opDescs :: [OpDesc] }
makeLenses ''DialectDesc

(#) :: TypeId -> TypeConstraint -> TypeVar
(#) = flip Of

(~>) :: [TypeVar] -> [TypeVar] -> OpTypeDesc
(~>) = MkOpTyDesc

(<-:) :: String -> OpTypeDesc -> OpDesc
(<-:) = MkOpDesc

t :: String -> TypeVar
t = Ty . MkT

infix 2 <-:
infix 3 ~>
infix 5 #

singlyPolymorphic :: TypeConstraint -> (Int, Int) -> String -> OpDesc
singlyPolymorphic tyCls (nIns, nOuts) on = on <-: inTys ~> outTys
    where
        inTys = replicate nIns (0#tyCls)
        outTys = replicate nOuts (0#tyCls)

putType :: (Member (State ConcreteTypes) r) => TypeId -> Type -> Sem r Type
putType tid ty = do
    assignments <- get
    put $ insert tid ty assignments
    return ty

-- get the type of a variable (if already generated), or generate a new type
getOrGenerateTypeOf :: (Member (State ConcreteTypes) r) => Int -> Sem r Type -> Sem r Type
getOrGenerateTypeOf i typeGenerator = do
    assignments <- get
    if i `member` assignments
        then return $ assignments ! i
        else typeGenerator >>= putType i

concretiseTypeVar :: (Members '[State ConcreteTypes, Embed (MLIRGen s)] r, HasTypeEnv s)
    => ConstraintLocation -> TypeVar -> Sem r Type
concretiseTypeVar cl tv = case tv of
    Ty ty -> return ty
    Of tyCstr i -> getOrGenerateTypeOf i $ do
        assignments :: ConcreteTypes <- get
        case cl of
            Input -> embed $ chooseValueWhereUnsafe @ValueId $ RT.runReader (asConstraint tyCstr) assignments
            Output -> embed (liftGen (RT.runReaderT (typeGen tyCstr) assignments :: Gen Type))

concretiseTypeVars :: (Members '[State ConcreteTypes, Embed (MLIRGen s)] r, HasTypeEnv s)
    => [ConstraintLocation] -> [TypeVar] -> Sem r [Type]
concretiseTypeVars = zipWithM concretiseTypeVar

runOpDefn :: (Members '[Embed (MLIRGen s)] r, HasTypeEnv s)
    => ConcreteTypes -> Sem (State ConcreteTypes ': r) a -> Sem r a
runOpDefn = evalState

standardGenerator :: (HasVarId s, HasTypeEnv s) => String -> OpDesc -> MLIRGen s MOperation
standardGenerator dName od = do
    -- pick a type for each of the polymorphic instances, from the existing types
    let froms = od ^. opTyDesc . fromDesc
        tos = od ^. opTyDesc . toDesc
        ins = replicate (length froms) Input
        outs = replicate (length tos) Output
    opTy <- runM $ runOpDefn empty $ do
                fromTy <- concretiseTypeVars ins froms
                toTy <- concretiseTypeVars outs tos
                return $ MkOpT fromTy toTy
    genPassthroughOp opTy (dName ++ "." ++ od ^. operName)

standardGenerators :: (HasVarId s, HasTypeEnv s) => DialectDesc -> [MLIRGen s MOperation]
standardGenerators MkDialectDesc {..} = map (standardGenerator _dialectName) _opDescs

generateAvailableType :: (
    Members '[Writer MOperation, State ConcreteTypes, Embed (MLIRGen s)] r, 
    HasTypeEnv s)
    => TypeConstraint ->  (Type -> MLIRGen s MOperation) -> Sem r Type
generateAvailableType tyCstr constantGen = do
    -- find type that satisfies type constraint
    assignments <- get
    mTy <- embed $ chooseValueWhere @ValueId $ RT.runReader (asConstraint tyCstr) assignments
    case mTy of
        Just ty ->
            -- can find type
            return ty
        Nothing -> do
            -- cannot find type, then 
            -- first choose a type
            chosenTy <- embed . liftGen $ RT.runReaderT (typeGen tyCstr) assignments
            -- use the value generator to generate value of chosen type
            valueGenerationOps <- embed $ constantGen chosenTy
            tell valueGenerationOps
            return chosenTy

-- lazily: in the sense that if a variable is unavailable, create constants to satisfy the requirement
concretiseTypeVarLazily :: (
    Members '[Writer MOperation, State ConcreteTypes, Embed (MLIRGen s)] r, 
    HasTypeEnv s)
    => (Type -> MLIRGen s MOperation) -> ConstraintLocation -> TypeVar -> Sem r Type
concretiseTypeVarLazily constantGen cl tv = case tv of
    Ty ty -> do
        assignments :: ConcreteTypes <- get
        case cl of
            Input -> generateAvailableType (Is ty) constantGen
            Output -> embed . liftGen $ RT.runReaderT (typeGen (Is ty)) assignments
    Of tyCstr i -> getOrGenerateTypeOf i $ do
        assignments :: ConcreteTypes <- get
        case cl of
            Input -> generateAvailableType tyCstr constantGen
            Output -> embed . liftGen $ RT.runReaderT (typeGen tyCstr) assignments

concretiseTypeVarsLazily :: (
    Members '[Writer MOperation, State ConcreteTypes, Embed (MLIRGen s)] r, 
    HasTypeEnv s)
    => (Type -> MLIRGen s MOperation) -> [ConstraintLocation] -> [TypeVar] -> Sem r [Type]
concretiseTypeVarsLazily valGenerator = zipWithM (concretiseTypeVarLazily valGenerator)

standardLazyGenerator :: (HasVarId s, HasTypeEnv s) 
    => (Type -> MLIRGen s MOperation) -> String -> OpDesc -> MLIRGen s MOperation
standardLazyGenerator constantGen dName od = do
    -- pick a type for each of the polymorphic instances, from the existing types
    let froms = od ^. opTyDesc . fromDesc
        tos = od ^. opTyDesc . toDesc
        ins = replicate (length froms) Input
        outs = replicate (length tos) Output
    (extraOps, opTy) <- runM $ runWriter $ runOpDefn empty $ do
                fromTy <- concretiseTypeVarsLazily constantGen ins froms
                toTy <- concretiseTypeVarsLazily constantGen outs tos
                return $ MkOpT fromTy toTy
    generatedOp <- genPassthroughOp opTy (dName ++ "." ++ od ^. operName)
    return (extraOps `mappend` generatedOp)

standardLazyGenerators :: (HasVarId s, HasTypeEnv s) => (Type -> MLIRGen s MOperation) -> DialectDesc -> [MLIRGen s MOperation]
standardLazyGenerators constantGen MkDialectDesc {..} = map (standardLazyGenerator constantGen _dialectName) _opDescs