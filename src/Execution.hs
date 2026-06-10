{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE ScopedTypeVariables #-}

module Execution where

import Ast
import Parser.Generic

newtype SemOutput s = SemOutput (Either String (String, s))
instance Functor SemOutput where
    fmap _ (SemOutput (Left x)) = SemOutput (Left x)
    fmap f (SemOutput (Right (s, x))) = SemOutput (Right (s, f x))
instance Applicative SemOutput where
    pure x = SemOutput (Right ("", x))
    SemOutput (Left x) <*> _ = SemOutput (Left x)
    _ <*> SemOutput (Left x) = SemOutput (Left x)
    SemOutput (Right (s, f)) <*> SemOutput (Right (s', x)) = SemOutput (Right (s ++ s', f x))
instance Monad SemOutput where
    SemOutput (Left x) >>= _ = SemOutput (Left x)
    SemOutput (Right (s, x)) >>= f =
        let sor = f x in case sor of
            SemOutput (Left x') -> SemOutput (Left x')
            SemOutput (Right (s', x')) -> SemOutput (Right (s ++ s', x'))

getState :: SemOutput s -> s
getState (SemOutput (Right (_, s))) = s
getState (SemOutput (Left err)) = error $ "cannot get state: " ++ err

fromEither :: Show a => Either a b -> b
fromEither (Right x) = x
fromEither (Left a) = error $ show a

parseOp :: String -> Operation
parseOp = fromEither . parseMlirOp