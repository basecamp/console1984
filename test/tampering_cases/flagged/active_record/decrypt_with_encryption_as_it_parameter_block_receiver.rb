ActiveRecord::Encryption.then { it }::Encryptor.new.decrypt(Person.first.ciphertext_for(:name))
