{-# LANGUAGE TemplateHaskell, LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances
           , FlexibleContexts, TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE StandaloneDeriving #-}

module Semantics.Embedding.Tensor where

import Ast

import Semantics.Embedding.Base
import Semantics.Embedding.InterpEffects.BlockCall
import Semantics.Embedding.InterpEffects.Assignment

import Polysemy
import Control.Lens hiding (ix, from)
import AstPrinting (showResult, showMlirTuple)

data Tensor v m a where
    TensorConstant :: [Result] -> [Attribute] -> Tensor v m [v]
    TensorGenerate :: [Result] -> [ValueId] -> (RegionEmbedding m v) -> Tensor v m [v]
    Cast :: [Result] -> [ValueId] -> Tensor v m [v]
    Extract :: [Result] -> [ValueId] -> Tensor v m [v]
    TensorInsert :: [Result] -> [ValueId] -> Tensor v m [v]
    Dim :: [Result] -> [ValueId] -> Tensor v m [v]
    TensorEmpty :: [Result] -> [ValueId] -> Tensor v m [v]
    TensorYield :: [ValueId] -> Tensor v m [v]
makeSem ''Tensor

instance Show (Tensor t m a) where
    show :: Tensor t m a -> String
    show (TensorConstant rs atr) = showResult rs ++ "tensor.constant " ++ showMlirTuple atr
    show (TensorGenerate rs vids _) = showResult rs ++ "tensor.generate " ++ showMlirTuple vids
    show (Cast rs vids) = showResult rs ++ "tensor.cast " ++ showMlirTuple vids
    show (Extract rs vids) = showResult rs ++ "tensor.extract " ++ showMlirTuple vids
    show (TensorInsert rs vids) = showResult rs ++ "tensor.insert " ++ showMlirTuple vids
    show (Dim rs vids) = showResult rs ++ "tensor.dim " ++ showMlirTuple vids
    show (TensorEmpty rs vids) = showResult rs ++ "tensor.empty " ++ showMlirTuple vids
    show (TensorYield vids) = "tensor.yield " ++ showMlirTuple vids

tensorConstantAttrb :: [Attribute] -> Bool
tensorConstantAttrb ["value" :^ DenseAttr {}] = True
tensorConstantAttrb _ = False

instance ToSem (Tensor t) t where
    toSem :: (Members '[BlockCall t, Assignment t, Tensor t] r) =>
        (Operation -> Sem r [t]) ->
        (Operation -> Sem r [t]) ->
        Operation -> Sem r [t]
    toSem bh _ (MkOp rs "tensor.generate" vids _ [rgn] _ _) = tensorGenerate rs (getIds vids) (toSemRegion bh rgn)
    toSem _ rh o = case o ^. name of
        "arith.constant" -> -- should really be in semantics for tensor
            if tensorConstantAttrb (o ^. attrs)
                then tensorConstant (o ^. results) (o ^. attrs)
                else rh o
        -- can also add types so we can check for compatibility
        "tensor.cast" -> cast (o ^. results) (getIds $ o ^. operands)
        "tensor.extract" -> extract (o ^. results) (getIds $ o ^. operands)
        "tensor.insert" -> tensorInsert (o ^. results) (getIds $ o ^. operands)
        "tensor.dim" -> dim (o ^. results) (getIds $ o ^. operands)
        "tensor.empty" -> tensorEmpty (o ^. results) (getIds $ o ^. operands)
        "tensor.yield" -> tensorYield (getIds $ o ^. operands)
        _ -> rh o