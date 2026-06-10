{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE GADTs #-}
{-# LANGUAGE FlexibleContexts #-}
{-# LANGUAGE ScopedTypeVariables #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE GeneralizedNewtypeDeriving #-}

module Semantics.Capabilities.VarId where

import Ast
import Utils

import Control.Monad.State.Class

class HasFreshId i s where
    getFreshId :: s -> (s, i)

    freshId :: MonadState s m => m i
    freshId = do
        (s', i) <- getFreshId <$> get
        put s'
        return i

newtype VarId   = VId { vId :: Int } deriving (Enum, Eq, Ord, Show)
class (HasFreshId VarId s) => HasVarId s where
    getFreshValId :: MonadState s m => m ValueId
    getFreshValId = MkId . vId <$> freshId

newtype FuncId  = FId { fId :: Int } deriving (Enum, Eq, Ord, Show)
class (HasFreshId FuncId s) => HasFuncId s where 
    getFreshFuncName :: MonadState s m => m Symbol
    getFreshFuncName = return "func" <++> (show . fId <$> freshId)

newtype BlockId = BId { bId :: Int } deriving (Enum, Eq, Ord, Show)
class (HasFreshId BlockId s) => HasBlockId s where
    getFreshBlockName :: MonadState s m => m BlockName
    getFreshBlockName = show . bId <$> freshId