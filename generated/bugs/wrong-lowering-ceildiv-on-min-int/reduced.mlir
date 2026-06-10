// -128 `ceildiv` 7, with an expected result of -18. But the following code will produce 18 
// when lowered using `--convert-arith-to-llvm`.

module {
  func.func @main() {
    %c7_i8 = arith.constant 7 : i8
    %c-128_i8 = arith.constant -128 : i8
    %0 = arith.ceildivsi %c-128_i8, %c7_i8 : i8
    vector.print %0 : i8
    return
  }
}