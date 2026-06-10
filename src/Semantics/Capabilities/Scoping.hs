{-# OPTIONS_GHC -Wall #-}

module Semantics.Capabilities.Scoping where

import Semantics.Embedding.InterpEffects.Scope
import Control.Monad.State.Class

class Scoping s where
    sNewScope :: RegionType -> s -> s
    sCloseScope :: s -> s

    newScope :: MonadState s m => RegionType -> m ()
    newScope rty = get >>= put . sNewScope rty

    closeScope :: MonadState s m => m ()
    closeScope = get >>= put . sCloseScope