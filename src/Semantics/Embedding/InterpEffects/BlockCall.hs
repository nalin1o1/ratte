{-# LANGUAGE TemplateHaskell, LambdaCase, BlockArguments, GADTs, AllowAmbiguousTypes, FlexibleInstances
           , TypeOperators, DataKinds, PolyKinds, ScopedTypeVariables #-}
{-# LANGUAGE InstanceSigs #-}
{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE MultiParamTypeClasses #-}
{-# LANGUAGE TypeApplications #-}
{-# LANGUAGE UndecidableInstances #-}
{-# LANGUAGE StandaloneDeriving #-}
{-# OPTIONS_GHC -Wno-unrecognised-pragmas #-}
{-# HLINT ignore "Use head" #-}

module Semantics.Embedding.InterpEffects.BlockCall where

import Polysemy

data BlockCall t m a where
    NewBlock :: String -> ([t] -> m [t]) -> BlockCall t m [t]
    RunBlock :: String -> [t] -> BlockCall t m [t]
    Clear :: BlockCall t m ()
makeSem ''BlockCall