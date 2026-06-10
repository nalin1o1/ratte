{-# LANGUAGE PatternSynonyms #-}

module Dialect.Builtin where
import Ast

import Text.Regex.Posix
    
-- Arith
pattern I1 :: Type
pattern I1 = MkT "i1"

pattern I8 :: Type
pattern I8 = MkT "i8"

pattern I16 :: Type
pattern I16 = MkT "i16"

pattern I32 :: Type
pattern I32 = MkT "i32"

pattern I64 :: Type
pattern I64 = MkT "i64"

i_ :: Int -> Type
i_ n = MkT $ "i" ++ show n

toI :: String -> Int
toI wStr = if wStr =~ "[0-9]+" then read wStr else error $ "invalid width: " ++ wStr

pattern Index :: Type
pattern Index = MkT "index"

pattern F32 :: Type
pattern F32 = MkT "f32"

pattern F64 :: Type
pattern F64 = MkT "f64"

-- LinAlg
data IterType = Reduction | Parallel
    deriving (Show, Eq)