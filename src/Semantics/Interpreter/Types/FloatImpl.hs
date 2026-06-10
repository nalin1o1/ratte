{-# OPTIONS_GHC -Wall #-}
{-# LANGUAGE InstanceSigs #-}
{-# LANGUAGE FlexibleInstances #-}
{-# LANGUAGE MultiParamTypeClasses #-}

module Semantics.Interpreter.Types.FloatImpl where

import Ast
import Constraint
import AstPrinting
import Semantics.Interpreter.Arith
import Semantics.Interpreter.Vector
import Data.Functor.Classes
import Semantics.Embedding.Base
import qualified Data.Kind

data FloatImpl (a :: Data.Kind.Type) = FloatImpl {fWidth :: Int, fVal :: Double}
    deriving (Show, Eq, Ord)

instance MLIRFloat FloatImpl where
    constantf_ :: AttrValue -> FloatImpl ()
    constantf_ (FloatAttr ty val) = FloatImpl (widthOfType ty) val
    constantf_ _ = error "Must be a float attribute."
    addf_ :: FloatImpl () -> FloatImpl () -> FloatImpl ()
    addf_ = (+)

instance Num (FloatImpl a) where
    (+) :: FloatImpl a -> FloatImpl a -> FloatImpl a
    FloatImpl w1 v1 + FloatImpl w2 v2
        | w1 == w2 = FloatImpl w1 (v1 + v2)
        | otherwise = error "width mismatch in addition."
    (*) :: FloatImpl a -> FloatImpl a -> FloatImpl a
    FloatImpl w1 v1 * FloatImpl w2 v2
        | w1 == w2 = FloatImpl w1 (v1 * v2)
        | otherwise = error "width mismatch in multiplication."
    (-) :: FloatImpl a -> FloatImpl a -> FloatImpl a
    FloatImpl w1 v1 - FloatImpl w2 v2
        | w1 == w2 = FloatImpl w1 (v1 - v2)
        | otherwise = error "width mismatch in subtraction."
    abs :: FloatImpl a -> FloatImpl a
    abs (FloatImpl w v) = FloatImpl w (abs v)
    signum :: FloatImpl a -> FloatImpl a
    signum (FloatImpl w v) = FloatImpl w (signum v)
    fromInteger :: Integer -> FloatImpl a
    fromInteger i = FloatImpl 64 (fromInteger i)

instance ShowMLIR (FloatImpl a) where
    showMlir _ (FloatImpl w f) = show f ++ " : f" ++ show w

instance Printable (FloatImpl a) where
    printVal :: FloatImpl a -> String
    printVal (FloatImpl _ v) = show v

instance Eq1 FloatImpl where
    liftEq :: (a -> b -> Bool) -> FloatImpl a -> FloatImpl b -> Bool
    liftEq _ (FloatImpl w1 f1) (FloatImpl w2 f2) = w1 == w2 && f1 == f2

instance PartialOrder (FloatImpl a) where
    comparable :: FloatImpl a -> FloatImpl a -> Bool
    comparable (FloatImpl w1 _) (FloatImpl w2 _) = w1 == w2
    (#<=) :: FloatImpl a -> FloatImpl a -> Bool
    (#<=) (FloatImpl _ f1) (FloatImpl _ f2) = f1 <= f2
instance Lattice (FloatImpl a) where
    join :: FloatImpl a -> FloatImpl a -> FloatImpl a
    join (FloatImpl w1 f1) (FloatImpl w2 f2)
        | w1 == w2 = FloatImpl w1 (max f1 f2)
        | otherwise = error "join: width mismatch."
    meet :: FloatImpl a -> FloatImpl a -> FloatImpl a
    meet (FloatImpl w1 f1) (FloatImpl w2 f2)
        | w1 == w2 = FloatImpl w1 (min f1 f2)
        | otherwise = error "meet: width mismatch."