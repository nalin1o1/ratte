module Utils where
    
import Data.List
import Control.Applicative

showSpaces :: Int -> String 
showSpaces n = replicate n ' '

showTab :: Int -> String
showTab n = intercalate "" (replicate n "    ")

(<<$>>) :: (Functor f1, Functor f2) => (a -> b) -> f1 (f2 a) -> f1 (f2 b)
f <<$>> a = (fmap . fmap) f a

(<++>) :: Monad m => m [a] -> m [a] -> m [a]
mas <++> mas' = (++) <$> mas <*> mas'

snocM :: Monad m => m [a] -> m a -> m [a]
snocM mas ma = mas <++> (return <$> ma)

(.&.) :: (a -> b) -> a -> b
f .&. a = f a

(<<*>>) :: (Applicative f1, Applicative f2) => f1 (f2 (a -> b)) -> f1 (f2 a) -> f1 (f2 b)
f <<*>> a = (liftA2 . liftA2) ($) f a

allEqual :: Eq a => [a] -> Bool
allEqual (x:xs) = all (== x) xs
allEqual [] = True

insertAt :: Int -> a -> [a] -> [a]
insertAt n x xs = take n xs ++ [x] ++ drop n xs

permutationsOfLength :: Int -> [a] -> [[a]]
permutationsOfLength n ls
    | n == 1 = map return ls
    | n > 1 && length ls >= n =
        let expand x l = [insertAt i x l | i <- [0..length l]]
            p' = permutationsOfLength (n-1) (tail ls)
            pw = concatMap (expand (head ls)) p'  -- permutations with head and length n
            po = permutationsOfLength n (tail ls) -- permutations without head and length n
        in pw ++ po
    | otherwise = []

isSublistOf :: Eq a => [a] -> [a] -> Bool
isSublistOf [] _ = True
isSublistOf (_:_) [] = False
isSublistOf (x:xs) (y:ys) = if x == y then isSublistOf xs ys else isSublistOf (x:xs) ys

differingIdx :: Integer -> [Int] -> [Int] -> [Integer]
differingIdx n (x:xs) (y:ys) = if x == y then differingIdx (n+1) xs ys else n : differingIdx (n+1) xs (y:ys)
differingIdx n xs [] = [n..n+fromIntegral (length xs)-1]
differingIdx _ [] (_:_) = error "differingIdx: larger list should contain all elems of the sublist"

chooseBasedOn :: [Bool] -> [a] -> [a] -> [a]
chooseBasedOn (b:bs) (x:xs) (y:ys) = if b then x : chooseBasedOn bs xs ys else y : chooseBasedOn bs xs ys
chooseBasedOn [] [] [] = []
chooseBasedOn _ _ _ = error "chooseBasedOn: lists should be of the same length"