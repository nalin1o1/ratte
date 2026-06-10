func.func @ceildivsi_i8(%v1 : i8, %v2 : i8) {
  %0 = arith.ceildivsi %v1, %v2 : i8
  vector.print %0 : i8
  return
}

func.func @ceildivsi() {
  %c7 = arith.constant 7 : i8
  %i8_min = arith.constant -128 : i8

  // ceildivsi should keep signs
  // forall w, y. (w > 0, y > 0) => -2^w `ceildiv` y : i_w < 0
  func.call @ceildivsi_i8(%i8_min, %c7) : (i8, i8) -> ()

  return
}

func.func @entry() {
  func.call @ceildivsi() : () -> ()
  return
}