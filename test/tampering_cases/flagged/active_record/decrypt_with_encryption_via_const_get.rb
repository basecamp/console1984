ActiveRecord.const_get(:Encryption)::Encryptor.new.decrypt(Person.first.ciphertext_for(:name))
