enum Abi {
  androidArm,
  androidArm64,
  androidX64,
  linuxArm,
  linuxArm64,
  linuxX64;

  static Abi current() => Abi.linuxX64;
}
