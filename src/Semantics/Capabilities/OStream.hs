{-# OPTIONS_GHC -Wall #-}

module Semantics.Capabilities.OStream where

class HasOStream s where 
    writeToStream :: String -> s -> s 
    readStream :: s -> [String]