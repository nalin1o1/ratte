{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE AllowAmbiguousTypes #-}

module Semantics.Capabilities.BlockCalls where

import Semantics.Capabilities.FunctionTable

class (HasFunctionTable t x s) => HasBlockCalls t x s where
    sClearBlocks :: s -> s