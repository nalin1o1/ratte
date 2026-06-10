{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE RankNTypes #-}
{-# LANGUAGE GADTs #-}

module Constants where

import Ast
import MLIRGen
import Semantics.Capabilities

import Dialect.Builtin
import Dialect.Arith

import AstPrinting
import Constraint

genConstant :: (HasVarId s, HasTypeEnv s) => Type -> MLIRGen s MOperation
genConstant (MkFuncType {}) = error "cannot generate constant of function type."
-- genConstant (MkTensorType {..}) = undefined
genConstant Index = genArithConstantIndex
genConstant t = if fixedWidthIntLike t
    then genArithConstantI (widthOfType t)
    else error $ "unsupported type (" ++ showMlir 0 t ++ ") for constant generation."