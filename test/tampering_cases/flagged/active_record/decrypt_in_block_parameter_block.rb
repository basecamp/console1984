Person.first.then { |person| ActiveRecord::Encryption::Encryptor.new.decrypt(person.ciphertext_for(:name)) }
